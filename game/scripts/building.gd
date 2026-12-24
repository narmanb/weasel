class_name Building
extends Node3D
## Something with walls. Keeps count of every lump that's left, lets him bite pieces out, and knows when it can't stand up any more.

var hint := Vector2.ZERO
var _job := -1
var _found := []
signal crumbled(at: Vector3, size: float, kind: int)                     # a loose bit dropped off
signal falling(b: Building)                                              # here it comes...
signal landed(b: Building, points: PackedVector3Array, power: float)    # ...and there it was

enum { STAND, SINK, TOPPLE, GONE }
const G := 26.0
const TOUGH := {"brick": 0.60, "blue": 0.56, "cream": 0.58, "bungalow": 0.52, "shop": 0.78, "tower": 1.9}   # weasel unit needed to get your teeth in
const TITLE := {"brick": "House", "blue": "House", "cream": "House", "bungalow": "Bungalow", "shop": "Bakery", "tower": "Office block"}

static var kinds := {}
static var plain: ShaderMaterial
static var far_mat: ShaderMaterial

var kind := ""
var dims := Vector3i.ONE
var cell := 1.0
var lo := Vector3.ZERO
var mass: PackedFloat32Array
var left: PackedByteArray           # 255 untouched, 128 the bitten edge, 0 long gone
var walls: PackedFloat32Array       # ground-level wall lines: ax az bx bz half-thickness
var level0: PackedFloat32Array      # what each storey-slice weighed when new
var total := 0.0
var eaten := 0.0
var state := STAND
var touched := false
var tough := 1.0
var box := AABB()
var height := 0.0
var flat_r := 0.0                    # footprint radius
var worry := 0.0                     # > 0: shaking, about to go
var fall_v := 0.0
var fall_t := 0.0
var tilt := 0.0
var tip := Vector2.ZERO              # which way it is going over
var pivot := Vector3.ZERO
var crumble := 0.0
var part_of: Building
var rest := Transform3D()
var _mi: MeshInstance3D
var _mat: ShaderMaterial
var _tex: ImageTexture3D
var _stale := false
var _check := 0.0
var _dirty := false
var now: PackedFloat32Array         # what each storey-slice weighs today

static func setup(g: Garden) -> void:
	kinds = load("res://assets/city/city.res").get_meta("kinds")
	plain = g.mat("res://shaders/city.gdshader", true); plain.set_shader_parameter("mats", load("res://assets/textures/materials.png"))
	far_mat = g.mat("res://shaders/city_far.gdshader"); far_mat.set_shader_parameter("mats", load("res://assets/textures/materials.png"))

static func make(k: String) -> Building:
	var b := Building.new(); var d: Dictionary = kinds[k]
	b.kind = k; b.dims = d.dims; b.cell = d.cell; b.lo = d.lo; b.mass = d.mass; b.walls = d.walls; b.tough = TOUGH[k]
	b.left.resize(b.mass.size()); b.left.fill(255); b.level0 = b._levels(); b.now = b.level0.duplicate(); b.box = d.mesh.get_aabb(); b.height = b.box.end.y
	for m in b.level0: b.total += m
	b.flat_r = Vector2(maxf(-b.box.position.x, b.box.end.x), maxf(-b.box.position.z, b.box.end.z)).length()
	b._mi = MeshInstance3D.new(); b._mi.mesh = d.mesh; b._mi.material_override = plain; b.add_child(b._mi)
	return b

func center() -> Vector2: return Vector2(position.x, position.z)

## Rooms are only drawn when there's a way to see them.
func look(inside: bool, in_the_way: bool, g: Garden) -> void:
	if state != STAND: return
	if touched or in_the_way: _bitten_mat(g)
	elif _mi.material_override != plain: _mi.material_override = plain
	_mi.mesh = _whole(kind) if inside or touched or in_the_way else _shell(kind)

static var _shells := {}
static func _whole(k: String) -> Mesh: return kinds[k].mesh
static func _shell(k: String) -> Mesh:            # the outside only, for buildings nobody can see into
	if not _shells.has(k): var m: ArrayMesh = kinds[k].mesh.duplicate(); m.surface_remove(1); _shells[k] = m
	return _shells[k]

func _bitten_mat(g: Garden) -> void:
	if _mat == null:
		_mat = g.mat("res://shaders/city_bitten.gdshader", true); _mat.set_shader_parameter("mats", load("res://assets/textures/materials.png"))
		_mat.set_shader_parameter("grid_lo", lo); _mat.set_shader_parameter("grid_inv", Vector3.ONE / (Vector3(dims) * cell))
		_tex = ImageTexture3D.new(); _tex.create(Image.FORMAT_R8, dims.x, dims.y, dims.z, false, _slices()); _mat.set_shader_parameter("left", _tex)
	_mi.material_override = _mat

func _slices() -> Array[Image]:
	var o: Array[Image] = []; var n := dims.x * dims.y
	for z in dims.z: o.append(Image.create_from_data(dims.x, dims.y, false, Image.FORMAT_R8, left.slice(z * n, z * n + n)))
	return o

func _levels() -> PackedFloat32Array:
	var o := PackedFloat32Array(); o.resize(dims.y); var i := 0
	for z in dims.z:
		for y in dims.y:
			for x in dims.x: o[y] += mass[i] * _frac(left[i]); i += 1
	return o

static func _frac(v: int) -> float: return clampf((v - 70) / 110.0, 0.0, 1.0)

func cell_at(p: Vector3) -> int:                  # p in local space; -1 outside
	var q := Vector3i(((p - lo) / cell).floor())
	if q.x < 0 or q.y < 0 or q.z < 0 or q.x >= dims.x or q.y >= dims.y or q.z >= dims.z: return -1
	return q.x + dims.x * (q.y + dims.y * q.z)

func solid_at(p: Vector3) -> bool: var i := cell_at(p); return i >= 0 and mass[i] > cell * cell * cell * 0.02 and left[i] > 120

## Somewhere near p that still has wall in it (used by the self-driving weasel).
func some_wall(p: Vector2) -> Vector2:
	var l := to_local(Vector3(p.x, 0, p.y)); var best := Vector2.ZERO; var bd := 1e9
	for i in 50:
		var q := Vector3(randi() % dims.x, randi() % mini(3, dims.y), randi() % dims.z); var j := int(q.x + dims.x * (q.y + dims.y * q.z))
		if left[j] < 150 or mass[j] < cell * cell * cell * 0.04: continue
		var c := lo + (q + Vector3.ONE * 0.5) * cell; var d := Vector2(c.x - l.x, c.z - l.z).length()
		if d < bd: bd = d; best = Vector2(c.x, c.z)
	var g := to_global(Vector3(best.x, 0, best.y)); return Vector2(g.x, g.z)

## Takes a round bite out of it. Returns how much building went down.
func bite(at: Vector3, r: float) -> float:
	var p := to_local(at); var a := Vector3i(((p - Vector3.ONE * (r + cell * 1.2) - lo) / cell).floor()); var b := Vector3i(((p + Vector3.ONE * (r + cell * 1.2) - lo) / cell).floor())
	a = a.clamp(Vector3i.ZERO, dims - Vector3i.ONE); b = b.clamp(Vector3i.ZERO, dims - Vector3i.ONE)
	var got := 0.0; var hit := false
	for z in range(a.z, b.z + 1):
		for y in range(a.y, b.y + 1):
			for x in range(a.x, b.x + 1):
				var i := x + dims.x * (y + dims.y * z); var was := left[i]
				if was == 0: continue
				var d := (lo + (Vector3(x, y, z) + Vector3.ONE * 0.5) * cell).distance_to(p) - r
				var v := int(clampf(0.5 + d / (2.4 * cell), 0.0, 1.0) * 255.0)
				if v < was: var m := mass[i] * (_frac(was) - _frac(v)); left[i] = v; hit = true; got += m; now[y] -= m
	if hit: _stale = true; _dirty = true; eaten += got; touched = touched or got > 0.0
	return got

func tick(dt: float, g: Garden) -> void:
	if touched and (_mat == null or _mi.material_override != _mat): look(true, true, g)
	if _job != -1 and WorkerThreadPool.is_task_completed(_job): _apply_loose()
	if _stale and _tex: _tex.update(_slices()); _stale = false
	match state:
		STAND:
			if not touched: return
			_check -= dt
			if worry > 0.0:
				worry -= dt; var k := 0.05 + 0.10 * (1.0 - worry); _mi.position = Vector3(sin(worry * 71.0), 0.0, cos(worry * 57.0)) * k
				if worry <= 0.0: _mi.position = Vector3.ZERO; _go()
			elif _check <= 0.0 and _dirty: _check = 0.16; _dirty = false; _survey()
		SINK:
			fall_t += dt; fall_v += G * 0.62 * dt; position.y -= fall_v * dt
			rotate_object_local(Vector3(tip.y, 0, -tip.x), dt * 0.05 * minf(fall_t, 1.0))
			_mi.position = Vector3(sin(fall_t * 63.0), 0, cos(fall_t * 51.0)) * 0.10
			if rest.origin.y - position.y > height * 0.93: _finish(PackedVector3Array([Vector3(rest.origin.x, 0, rest.origin.z)]), 1.0)
		TOPPLE:
			fall_t += dt; fall_v += (G * 1.5 / height * sin(maxf(tilt, 0.12))) * dt; tilt += fall_v * dt
			var ax := Vector3(tip.y, 0, -tip.x); var q := Basis(ax, tilt)
			transform = Transform3D(q * rest.basis, pivot + q * (rest.origin - pivot))
			if tilt > 1.40 and crumble <= 0.0:
				crumble = 0.01; var pts := PackedVector3Array(); var n := int(height / 9.0) + 1
				for i in n: pts.append(pivot + Vector3(tip.x, 0, tip.y) * height * (i + 0.5) / n)
				landed.emit(self, pts, 1.6)
			if crumble > 0.0: crumble += dt * 2.2; _mat.set_shader_parameter("crumble", crumble)
			if crumble > 0.9: _end()

func _finish(p: PackedVector3Array, power: float) -> void: landed.emit(self, p, power); _end()
func _end() -> void: state = GONE; visible = false

## Is there still enough holding it up? Loose bits drop; a weak storey brings down all above it.
func _survey() -> void:
	var bad := -1; var sum := 0.0
	for m in now: sum += m
	var load_ := sum
	for y in mini(dims.y - 1, int(dims.y * 0.62)):
		load_ -= now[y]
		if load_ < total * 0.06: break
		if level0[y] > 0.0 and now[y] < level0[y] * 0.44: bad = y; break
	if bad < 0 and sum < total * 0.30: bad = 0
	if bad >= 0: worry = 0.55; tip = _lean(bad); return
	_drop_loose()

## From what's left of the weak storey towards the weight above it.
func _lean(y0: int) -> Vector2:
	var s := Vector3.ZERO; var up := Vector3.ZERO; var i := 0
	for z in dims.z:
		for y in dims.y:
			for x in dims.x:
				var m := mass[i] * _frac(left[i]); i += 1
				if y <= y0 + 1: s += Vector3(x * m, m, z * m)
				else: up += Vector3(x * m, m, z * m)
	if s.y <= 0.0 or up.y <= 0.0: return Vector2.from_angle(randf() * TAU) * 0.1
	var l := Vector3(up.x / up.y - s.x / s.y, 0, up.z / up.y - s.z / s.y) * cell; l = basis * l
	return Vector2(l.x, l.z)

func _go() -> void:
	rest = transform; touched = true
	var off := tip.length(); var slender := height / maxf(box.size.x, box.size.z)
	if off < 0.02: tip = Vector2.from_angle(randf() * TAU)
	if slender > 1.6 and hint != Vector2.ZERO: tip = tip.normalized() * 0.7 + hint           # falls where the player can watch
	tip = tip.normalized()
	if slender > 1.6: state = TOPPLE; tilt = 0.02; fall_v = 0.10; pivot = Vector3(position.x, 0, position.z) + Vector3(tip.x, 0, tip.y) * minf(box.size.x, box.size.z) * 0.42
	else: state = SINK
	falling.emit(self)

## Which bits no longer hang on to anything that stands on the ground? Worked out on another core, applied when it's ready.
func _drop_loose() -> void:
	if _job != -1: return
	_found = []; _job = WorkerThreadPool.add_task(_find_loose.bind(left.duplicate(), mass, dims, cell, _found))

static func _find_loose(was: PackedByteArray, weight: PackedFloat32Array, size: Vector3i, cl: float, out: Array) -> void:
	var n := was.size(); var seen := PackedByteArray(); seen.resize(n); var q := PackedInt32Array(); var need := cl * cl * cl * 0.015; var row := size.x; var plane := size.x * size.y
	for z in size.z:
		for x in size.x:
			for y in mini(2, size.y):
				var i := x + row * y + plane * z
				if weight[i] > need and was[i] > 105: seen[i] = 1; q.append(i)
	var h := 0
	while h < q.size():
		var i := q[h]; h += 1; var x := i % row; var y := (i / row) % size.y; var z := i / plane
		for c in range(maxi(z - 1, 0), mini(z + 2, size.z)):
			for b in range(maxi(y - 1, 0), mini(y + 2, size.y)):
				for a in range(maxi(x - 1, 0), mini(x + 2, size.x)):
					if absi(a - x) + absi(b - y) + absi(c - z) > 2: continue
					var j := a + row * b + plane * c
					if not seen[j] and weight[j] > need and was[j] > 105: seen[j] = 1; q.append(j)
	var loose := PackedInt32Array()
	for i in n:
		if seen[i] or was[i] == 0: continue
		if was[i] <= 105 or weight[i] <= need:                                          # the ragged edge of something still standing
			var x := i % row; var y := (i / row) % size.y; var z := i / plane
			if (x > 0 and seen[i - 1]) or (x < size.x - 1 and seen[i + 1]) or (y > 0 and seen[i - row]) or (y < size.y - 1 and seen[i + row]) or (z > 0 and seen[i - plane]) or (z < size.z - 1 and seen[i + plane]): continue
		loose.append(i)
	out.append(loose)

func _apply_loose() -> void:
	WorkerThreadPool.wait_for_task_completion(_job); _job = -1
	if _found.is_empty() or state != STAND: return
	var told := 0; var need := cell * cell * cell * 0.015; var plane := dims.x * dims.y
	for i: int in _found[0]:
		if left[i] == 0: continue
		if mass[i] * _frac(left[i]) > need * 6.0 and told < 7 and randf() < 0.4: told += 1; crumbled.emit(to_global(lo + (Vector3(i % dims.x, (i / dims.x) % dims.y, i / plane) + Vector3.ONE * 0.5) * cell), cell * 0.55, 0)
		now[(i / dims.x) % dims.y] -= mass[i] * _frac(left[i]); left[i] = 0; _stale = true

func _exit_tree() -> void:
	if _job != -1: WorkerThreadPool.wait_for_task_completion(_job); _job = -1
