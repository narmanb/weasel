class_name City
extends Node3D
## The suburb: every fence, bin, car, house and person in it. All of it is food sooner or later.
## Things are plain records drawn in bulk (one draw call per kind), so there can be thousands.

class Thing:
	var kind := ""
	var at := Vector2.ZERO
	var y := 0.0
	var rot := 0.0
	var sc := 1.0
	var r := 1.0                    # how big a mouthful
	var hit := 0.5                  # how wide it is to bump into
	var half := 0.0                 # half length, for long things
	var along := Vector2.RIGHT      # which way the length runs
	var tint := Color.WHITE
	var gone := false
	var flat_ := 0.0                # 1 = pancake
	var wob := 0.0
	var vel := Vector2.ZERO
	var vy := 0.0
	var tumble := Vector3.ZERO
	var spin := Vector3.ZERO
	var slot := -1
	var batch: Batch
	var cell := Vector2i.ZERO
	var loose := false              # rolls away when nudged
	var moving := false
	var alarm := 0.0
	var home: Building              # houses: the full version, while he's close
	func nearest(p: Vector2) -> Vector2: return at if half <= 0.0 else at + along * clampf((p - at).dot(along), -half, half)
	func pos3() -> Vector3: return Vector3(at.x, y, at.y)

class Batch:
	var kind := ""
	var things: Array[Thing] = []
	var views: Array[MultiMeshInstance3D] = []     # a mesh may need several parts (trunk + leaves)
	var mids: Array[MultiMeshInstance3D] = []      # simpler shape, still casts a shadow
	var fars: Array[MultiMeshInstance3D] = []      # simpler shape, too far off for its shadow to show
	var levels: Array = []                         # [views, mids, fars]
	var reach := 60.0
	var lod := 1e9                                 # distance from the camera at which the simpler shape takes over
	func room() -> int: return views[0].multimesh.instance_count
	var custom := true

const STREET_Z := 46.0
const PITCH := 100.0
const BLOCK := 220.0
const BOUNDS := Rect2(-325.0, -270.0, 650.0, 630.0)
const YARD := 27.0
const PAINT := [Color(0.55, 0.02, 0.015), Color(0.02, 0.15, 0.36), Color(0.80, 0.42, 0.03), Color(0.03, 0.22, 0.12), Color(0.70, 0.68, 0.62), Color(0.05, 0.05, 0.06), Color(0.16, 0.38, 0.45), Color(0.42, 0.16, 0.30), Color(0.62, 0.20, 0.03)]
## r = mouthful, hit = bump radius, half = half length (long things), crumb = what flies out of his mouth
const KINDS := {
	"ball": {"r": 0.42, "hit": 0.42, "name": "Beach ball", "crumb": Color(0.95, 0.4, 0.3), "loose": true},
	"gnome": {"r": 0.46, "hit": 0.26, "name": "Garden gnome", "crumb": Color(0.85, 0.2, 0.15), "loose": true},
	"cone": {"r": 0.50, "hit": 0.36, "name": "Traffic cone", "crumb": Color(1.0, 0.4, 0.1), "loose": true},
	"flamingo": {"r": 0.60, "hit": 0.22, "name": "Flamingo", "crumb": Color(1.0, 0.45, 0.65), "loose": true},
	"hydrant": {"r": 0.72, "hit": 0.42, "name": "Fire hydrant", "crumb": Color(0.85, 0.15, 0.1)},
	"mailbox": {"r": 0.80, "hit": 0.22, "name": "Somebody's post", "crumb": Color(0.95, 0.92, 0.82)},
	"bbq": {"r": 0.85, "hit": 0.62, "name": "Barbecue", "crumb": Color(0.5, 0.1, 0.08), "loose": true},
	"bin": {"r": 0.88, "hit": 0.55, "name": "Wheelie bin", "crumb": Color(0.3, 0.45, 0.3), "loose": true},
	"picket": {"r": 1.05, "hit": 0.10, "half": 2.0, "name": "Picket fence", "crumb": Color(0.96, 0.94, 0.88)},
	"bench": {"r": 1.10, "hit": 0.45, "half": 1.3, "name": "Bench", "crumb": Color(0.6, 0.4, 0.22)},
	"boards": {"r": 1.35, "hit": 0.12, "half": 2.0, "name": "Fence", "crumb": Color(0.66, 0.46, 0.28)},
	"sign": {"r": 1.35, "hit": 0.12, "name": "Stop sign", "crumb": Color(0.85, 0.15, 0.1)},
	"pool": {"r": 1.55, "hit": 2.0, "name": "Paddling pool", "crumb": Color(0.4, 0.8, 0.95)},
	"hedge": {"r": 1.60, "hit": 1.5, "name": "Hedge", "crumb": Color(0.35, 0.5, 0.18), "soft": true},
	"tramp": {"r": 1.70, "hit": 1.9, "name": "Trampoline", "crumb": Color(0.2, 0.45, 0.8)},
	"lamp": {"r": 1.85, "hit": 0.22, "name": "Lamp post", "crumb": Color(1.0, 0.9, 0.6)},
	"shelter": {"r": 2.10, "hit": 1.0, "half": 2.3, "name": "Bus stop", "crumb": Color(0.75, 0.3, 0.25)},
	"hatch": {"r": 2.05, "hit": 1.5, "half": 1.8, "name": "Hatchback", "crumb": Color(0.75, 0.78, 0.8), "car": true},
	"pickup": {"r": 2.35, "hit": 1.7, "half": 2.7, "name": "Pickup truck", "crumb": Color(0.75, 0.78, 0.8), "car": true},
	"van": {"r": 2.55, "hit": 1.75, "half": 2.6, "name": "Delivery van", "crumb": Color(0.85, 0.82, 0.7), "car": true},
	"shed": {"r": 2.45, "hit": 1.8, "half": 0.6, "name": "Shed", "crumb": Color(0.62, 0.42, 0.25)},
	"tree": {"r": 2.70, "hit": 0.75, "name": "Tree", "crumb": Color(0.40, 0.55, 0.20)},
	"bus": {"r": 4.00, "hit": 2.2, "half": 6.4, "name": "Double-decker bus", "crumb": Color(0.8, 0.15, 0.1), "car": true},
	"rubble_a": {"r": 0.95, "hit": 0.6, "name": "Concrete", "crumb": Color(0.72, 0.68, 0.62), "loose": true},
	"rubble_b": {"r": 0.95, "hit": 0.6, "name": "Bricks", "crumb": Color(0.72, 0.35, 0.22), "loose": true},
	"cap": {"r": 0.45, "hit": 0.3, "name": "Hat", "crumb": Color(0.4, 0.5, 0.8), "loose": true},
	"shoe": {"r": 0.30, "hit": 0.2, "name": "Shoe", "crumb": Color(0.6, 0.5, 0.4), "loose": true},
	"brick": {"r": 9.0, "hit": 8.0, "half": 2.0, "name": "Whole house", "crumb": Color(0.72, 0.38, 0.26), "house": true},
	"blue": {"r": 9.0, "hit": 8.0, "half": 0.6, "name": "Whole house", "crumb": Color(0.5, 0.65, 0.75), "house": true},
	"cream": {"r": 9.2, "hit": 7.6, "half": 3.0, "name": "Whole house", "crumb": Color(0.9, 0.85, 0.7), "house": true},
	"bungalow": {"r": 8.6, "hit": 7.0, "half": 7.0, "name": "Whole bungalow", "crumb": Color(0.9, 0.75, 0.45), "house": true},
	"shop": {"r": 10.0, "hit": 8.4, "half": 1.4, "name": "Entire bakery", "crumb": Color(0.75, 0.4, 0.3), "house": true},
	"tower": {"r": 32.0, "hit": 12.5, "name": "Office block", "crumb": Color(0.75, 0.7, 0.62), "house": true},
}
const WARM := ["bungalow", "brick", "tower"]
const WHEELS := {"hatch": Vector4(2.15, -2.15, 0.70, 1.60), "pickup": Vector4(2.75, -2.75, 0.82, 1.78), "van": Vector4(2.75, -2.75, 0.78, 1.80), "bus": Vector4(5.6, -5.2, 1.0, 2.2)}
const HASH := 16.0

var garden: Garden
var batches := {}
var order: Array[Batch] = []
var hash_ := {}                      # Vector2i -> Array[Thing]
var lots := {}                       # Vector2i -> [[house, middle, half size], ...]
var active: Array[Thing] = []        # things in motion
var traffic: Array[Thing] = []
var houses: Array[Thing] = []
var near_houses: Array[Building] = []
var close: Array[Thing] = []         # within reach this frame
var street_parts := {}
var kit := {}
var turn_ := 0
var back_ := 0
var promote_wait := 0.0
var view_from := Vector2.ZERO
var view_far := 60.0
var cam_up := 5.0                    # how far the camera hangs back from him
var shade_far := 40.0
var flights: Array[Dictionary] = []
var flight_nodes: Array[MultiMeshInstance3D] = []
var flight_i := 0
var mats := {}
var backdrop: Array[MultiMeshInstance3D] = []
signal building_ready(b: Building)

func setup(g: Garden) -> void:
	garden = g
	street_parts = load("res://assets/city/street.res").get_meta("parts"); kit = load("res://assets/city/kit.res").get_meta("kinds")
	Building.setup(g)
	var kit_mat := g.mat("res://shaders/city_kit.gdshader"); kit_mat.set_shader_parameter("mats", load("res://assets/textures/materials.png"))
	var leaf := g.mat("res://shaders/leaves.gdshader"); leaf.set_shader_parameter("light_", Color(0.45, 0.56, 0.16)); leaf.set_shader_parameter("dark", Color(0.10, 0.19, 0.05)); leaf.set_shader_parameter("vary", 1.0)
	var bush := leaf.duplicate(); bush.set_shader_parameter("light_", Color(0.42, 0.52, 0.17))
	var bark := g.scenery_mat
	for k: String in KINDS:
		var d: Dictionary = KINDS[k]; var b := Batch.new(); b.kind = k; var shade: bool = d.r > 0.4
		if k == "tree": b.views = [_view(g.parts["trunk_far"], bark, true), _view(g.parts["crown_far"], leaf, true)]; b.mids = [_view(g.parts["trunk_low"], bark, true), _view(g.parts["crown_low"], leaf, true)]; b.fars = [_view(g.parts["trunk_low"], bark, false), _view(g.parts["crown_low"], leaf, false)]; b.custom = false; b.reach = 400.0; b.lod = 52.0
		elif k == "hedge": b.views = [_view(g.parts["bush"], bush, true)]; b.mids = [_view(g.parts["bush_low"], bush, true)]; b.fars = [_view(g.parts["bush_low"], bush, false)]; b.custom = false; b.reach = 160.0; b.lod = 34.0
		elif d.has("house"): b.views = [_view(Building.kinds[k + "_low"].mesh, Building.far_mat, true)]; b.fars = [_view(Building.kinds[k + "_low"].mesh, Building.far_mat, false)]; b.reach = 900.0
		elif kit.has(k): b.views = [_view(kit[k].mesh, kit_mat, shade)]; b.reach = 90.0 if d.r < 2.0 else 160.0; mats[k] = kit_mat
		else:
			var m := g.mat("res://shaders/street.gdshader")
			if WHEELS.has(k): m.set_shader_parameter("wheel", WHEELS[k]); m.set_shader_parameter("car", WHEELS.keys().find(k) + 1)
			mats[k] = m; b.views = [_view(street_parts[k], m, shade)]; b.reach = clampf(d.r * 65.0, 35.0, 200.0)
			if street_parts.has(k + "_far"): b.mids = [_view(street_parts[k + "_far"], m, true)]; b.fars = [_view(street_parts[k + "_far"], m, false)]; b.lod = 48.0; b.reach = 320.0
		if b.fars.is_empty() and shade: b.fars = [_view(b.views[0].multimesh.mesh, b.views[0].material_override, false)]
		b.levels = [b.views, b.mids, b.fars]
		batches[k] = b; order.append(b)
	for i in 8:
		var v := _view(null, null, true); v.multimesh.instance_count = 1; v.visible = false; flight_nodes.append(v)
	_plan()
	for b in order: _grow(b)
	_backdrop()
	var warm: Array[Building] = []                                  # let the phone prepare every broken wall now instead of mid-rampage
	for k: String in WARM: var b := Building.make(k); b.position = Vector3(0, -400, 0); add_child(b); b._bitten_mat(g); b._mi.mesh = Building._whole(k); warm.append(b)
	var tw := create_tween(); tw.tween_interval(0.6); tw.tween_callback(func() -> void: for b in warm: b.queue_free())

## The rest of town, far enough away to be scenery: never touched, never moved, drawn a district at a time.
func _backdrop() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 7; var kinds := ["brick", "blue", "cream", "bungalow"]; var spots := {}
	for k in range(-9, 11):
		for side: float in [1.0, -1.0]:
			for bx in range(-4, 5):
				for i in 6:
					var at := Vector2(bx * BLOCK - 75.0 + i * 30.0, STREET_Z + k * PITCH + side * 24.0)
					if absf(at.x) < 300.0 and k > -4 and k < 4: continue
					var part := Vector2i(clampi(int(floor((at.x + 325.0) / 650.0)), -1, 1), clampi(int(floor((at.y + 270.0) / 630.0)), -1, 1)); var kind: String = kinds[rng.randi() % 4]
					var c := rng.randf_range(0.88, 1.06); _spot(spots, part, kind, Transform3D(Basis(Vector3.UP, PI if side > 0.0 else 0.0), Vector3(at.x, 0, at.y)), Color(c, c, c, 1))
					for n in 2: _spot(spots, part, "tree", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.9, 1.4)), Vector3(at.x + rng.randf_range(-14, 14), 0.25, at.y + side * rng.randf_range(15, 24))), Color.WHITE)
					_spot(spots, part, "trunk", spots[part]["tree"][-1][0], Color.WHITE)
	for part: Vector2i in spots:
		for kind: String in spots[part]:
			var l: Array = spots[part][kind]; var v := (_view(garden.parts["crown_low"], batches["tree"].views[1].material_override, false) if kind == "tree" else (_view(garden.parts["trunk_low"], garden.scenery_mat, false) if kind == "trunk" else _view(Building.kinds[kind + "_low"].mesh, Building.far_mat, false)))
			v.multimesh.instance_count = l.size(); var box := AABB(l[0][0].origin, Vector3.ZERO)
			for i in l.size(): v.multimesh.set_instance_transform(i, l[i][0]); v.multimesh.set_instance_custom_data(i, l[i][1]); box = box.expand(l[i][0].origin)
			v.custom_aabb = box.grow(16.0); v.visible = false; backdrop.append(v)

func _spot(o: Dictionary, part: Vector2i, kind: String, x: Transform3D, c: Color) -> void:
	if not o.has(part): o[part] = {}
	if not o[part].has(kind): o[part][kind] = []
	o[part][kind].append([x, c])

func _view(mesh: Mesh, m: Material, shadow: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = mesh
	var v := MultiMeshInstance3D.new(); v.multimesh = mm; v.material_override = m; v.custom_aabb = AABB(Vector3(-2000, -10, -2000), Vector3(4000, 200, 4000))
	if not shadow: v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(v); return v

func _grow(b: Batch, spare := 12) -> void:
	for l: Array in b.levels:
		for v: MultiMeshInstance3D in l: v.multimesh.instance_count = b.things.size() + spare; v.multimesh.visible_instance_count = 0

# ------------------------------------------------------------------------------------ street plan

func add(kind: String, at: Vector2, rot := 0.0, sc := 1.0, tint := Color.WHITE) -> Thing:
	var d: Dictionary = KINDS[kind]; var t := Thing.new()
	t.kind = kind; t.at = at; t.rot = rot; t.sc = sc; t.r = d.r * sc; t.hit = d.hit * sc; t.half = d.get("half", 0.0) * sc; t.tint = tint; t.loose = d.get("loose", false)
	t.along = Vector2(sin(rot), cos(rot)) if d.has("car") else Vector2(cos(rot), -sin(rot))
	t.batch = batches[kind]; t.batch.things.append(t); _file(t)
	if d.has("house"):
		houses.append(t); var bx: AABB = Building.kinds[kind + "_low"].mesh.get_aabb(); var c := Vector2(bx.get_center().x, bx.get_center().z).rotated(-rot) + at; var h := Vector2(bx.size.x, bx.size.z) * 0.5
		for x in range(int(floor((c.x - h.x - 1.0) / 32.0)), int(floor((c.x + h.x + 1.0) / 32.0)) + 1):
			for y in range(int(floor((c.y - h.y - 1.0) / 32.0)), int(floor((c.y + h.y + 1.0) / 32.0)) + 1): lots.get_or_add(Vector2i(x, y), []).append([t, c, h])
	return t

func _file(t: Thing) -> void:
	t.cell = Vector2i((t.at / HASH).floor())
	if not hash_.has(t.cell): hash_[t.cell] = []
	hash_[t.cell].append(t)

func shift(t: Thing) -> void:                       # moved: keep the phone book up to date
	var c := Vector2i((t.at / HASH).floor())
	if c != t.cell: hash_[t.cell].erase(t); _file(t)

func remove(t: Thing) -> void:
	t.gone = true; hash_[t.cell].erase(t); t.batch.things.erase(t); active.erase(t); traffic.erase(t); houses.erase(t); _show(t, true)

func around(p: Vector2, reach: float) -> Array[Thing]:
	var o: Array[Thing] = []; var a := Vector2i(((p - Vector2.ONE * (reach + 10.0)) / HASH).floor()); var b := Vector2i(((p + Vector2.ONE * (reach + 10.0)) / HASH).floor())
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			var l: Variant = hash_.get(Vector2i(x, y))
			if l != null:
				for t: Thing in l:
					if t.nearest(p).distance_to(p) < reach + t.hit: o.append(t)
	return o

func _plan() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 90
	var kinds := ["brick", "blue", "cream", "bungalow"]; var last := ""
	for k in range(-3, 4):
		for side: float in [1.0, -1.0]:
			for bx in range(-1, 2):
				for i in 6:
					var u := bx * BLOCK - 75.0 + i * 30.0; var z0 := STREET_Z + k * PITCH; var at := Vector2(u, z0 + side * 24.0); var face := PI if side > 0.0 else 0.0
					var yard := absf(u) < 31.0 and absf(at.y) < 45.0
					if yard: continue
					if k == 0 and side > 0.0 and bx == 1 and i < 2:
						if i == 0: _tower(Vector2(150.0, 80.0))
						continue
					var rich := bx == 0 and (k == 0 or (k == -1 and side > 0.0)) or (k == 0 and absi(bx) == 1 and (i == 0 if bx == 1 else i == 5))
					if k == 0 and side > 0.0 and bx == 0 and i == 5: _shop(at, face, rng); continue
					var kind: String = kinds[rng.randi() % 4]
					while kind == last: kind = kinds[rng.randi() % 4]
					last = kind
					var tone := Color(rng.randf_range(0.86, 1.08), rng.randf_range(0.88, 1.06), rng.randf_range(0.86, 1.08))
					add(kind, at - Vector2(4.6 * cos(face) if kind == "bungalow" else 0.0, 0.0), face, 1.0, tone)
					_lot(at, side, kind, rich, rng)
	for i in 56:                                                       # the hedge round the picnic yard, with a way out to the street
		var a := i / 56.0 * TAU
		if absf(wrapf(a - PI * 0.5, -PI, PI)) < 0.17: continue
		add("hedge", Vector2.from_angle(a) * rng.randf_range(28.9, 30.2), rng.randf() * TAU, rng.randf_range(1.0, 1.35))
	for x in [-6.4, 6.4]: add("lamp", Vector2(x, 38.8), 0.0, 1.0)
	for d in [["bin", -7.6, 37.6], ["bench", 10.5, 37.4], ["cone", 3.4, 42.2], ["cone", 4.6, 42.8], ["cone", 5.9, 42.4], ["hydrant", -12.0, 38.6], ["gnome", -5.4, 33.5], ["gnome", -4.6, 34.0], ["ball", 6.0, 33.0]]: add(d[0], Vector2(d[1], d[2]), rng.randf_range(-0.4, 0.4), 1.0, PAINT[3])
	for p in [Vector2(-21, 33), Vector2(20, 34), Vector2(-26, -33), Vector2(4, -36), Vector2(27, -32), Vector2(-10, -35)]: add("tree", p, rng.randf() * TAU, rng.randf_range(0.95, 1.3))
	_drive(rng)

func _lot(c: Vector2, side: float, kind: String, rich: bool, rng: RandomNumberGenerator) -> void:
	var L := func(u: float, v: float) -> Vector2: return Vector2(c.x + u, c.y + side * (v - 24.0))      # v = distance from the middle of the road
	var out := 0.0 if side > 0.0 else PI                                # facing away from the road
	var wood := Color(0.62, 0.42, 0.26).lerp(Color(0.40, 0.33, 0.28), rng.randf())
	if rng.randf() < 0.62: add("tree", L.call([-9.5, 9.0].pick_random() if false else (-9.5 if rng.randf() < 0.5 else 9.0), 12.6), rng.randf() * TAU, rng.randf_range(0.75, 1.05))
	if rng.randf() < (0.55 if rich else 0.32):
		var k: String = ["hatch", "hatch", "pickup", "van"][rng.randi() % 4]; add(k, L.call(rng.randf_range(-8, 8), 4.1), PI * 0.5 if rng.randf() < 0.5 else -PI * 0.5, 1.0, PAINT[rng.randi() % PAINT.size()])
	if rng.randf() < (0.75 if rich else 0.45): add("tree", L.call(rng.randf_range(-12, 12), rng.randf_range(40, 47)), rng.randf() * TAU, rng.randf_range(0.9, 1.4))
	if not rich:
		if rng.randf() < 0.30: add("shed", L.call(rng.randf_range(-10, 10), 43.0), out, 1.0, wood)
		if rng.randf() < 0.5:
			for i in 4: add("hedge", L.call(15.0, 13.0 + i * 3.4), rng.randf() * TAU, 0.95)
		return
	var white := Color(0.92, 0.90, 0.84) if rng.randf() < 0.7 else Color(0.45, 0.62, 0.66)
	if rng.randf() < 0.8:
		for u in [-12.6, -8.6, -4.6, 4.6, 8.6, 12.6]: add("picket", L.call(u, 10.7), out + PI, 1.0, white)
	else:
		for u in [-12.5, -9.0, -5.5, 5.5, 9.0, 12.5]: add("hedge", L.call(u, 11.3), rng.randf() * TAU, 0.72)
	add("mailbox", L.call(2.3, 9.3), out + PI, 1.0, PAINT[rng.randi() % PAINT.size()])
	add("bin", L.call(-4.0, 9.0), out + PI + rng.randf_range(-0.3, 0.3), 1.0, [PAINT[3], PAINT[1], Color(0.10, 0.10, 0.11)][rng.randi() % 3])
	if rng.randf() < 0.5: add("bin", L.call(-5.4, 9.2), out + PI + rng.randf_range(-0.3, 0.3), 1.0, PAINT[4])
	if rng.randf() < 0.5: add("lamp", L.call(15.0, 6.7), out + PI, 1.0)
	if rng.randf() < 0.3: add("hydrant", L.call(7.0, 6.8), out, 1.0)
	for q in ["gnome", "gnome", "flamingo", "flamingo", "ball"]:
		if rng.randf() < 0.45: add(q, L.call((1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(2.6, 11.0), rng.randf_range(12.2, 15.4)), out + PI + rng.randf_range(-0.7, 0.7), rng.randf_range(0.9, 1.15), PAINT[rng.randi() % 9])
	add(["tramp", "pool", "pool", "bbq"][rng.randi() % 4], L.call(rng.randf_range(2, 8), rng.randf_range(37, 42)), rng.randf() * TAU)
	if rng.randf() < 0.6: add("bbq", L.call(rng.randf_range(-6, 0), 35.0), rng.randf() * TAU)
	if rng.randf() < 0.65: add("shed", L.call(-10.0, 44.0), out + PI, 1.0, wood)
	if rng.randf() < 0.5: add("bench", L.call(rng.randf_range(-7, 2), 38.5), out + rng.randf_range(-0.4, 0.4), 1.0, wood)
	for i in 6: add("boards", L.call(15.0, 27.5 + i * 4.0), PI * 0.5, 1.0, wood)
	if side < 0.0 or true:
		for i in 7:
			if absf(c.x) > 31.0 or c.y > 60.0: add("boards", L.call(-12.5 + i * 4.1, 49.6), out, 1.0, wood)

func _shop(at: Vector2, face: float, rng: RandomNumberGenerator) -> void:
	add("shop", at + Vector2(0, -2.0), face)
	for x in [-6.0, 1.0]: add("bench", at + Vector2(x, -13.2), 0.0, 1.0, Color(0.5, 0.33, 0.2))
	add("shelter", Vector2(at.x - 22.0, STREET_Z + 8.6), PI, 1.0)
	for i in 5: add("bin", at + Vector2(12.0, 2.0 + i * 1.6), PI * 0.5, 1.0, PAINT[5 if i % 2 else 3])
	add("sign", Vector2(100.6, 55.0), PI * 0.5); add("sign", Vector2(119.0, 37.5), -PI * 0.5); add("hydrant", Vector2(97.0, 53.2)); add("lamp", Vector2(101.5, 53.5), PI)

func _tower(at: Vector2) -> void:
	add("tower", at, PI)
	for d in [["bench", -9.0, -17.0], ["bench", 9.0, -17.0], ["lamp", -16.0, -18.0], ["lamp", 16.0, -18.0], ["tree", -15.5, -13.0], ["tree", 15.5, -13.0], ["bin", -6.0, -17.0], ["cone", 3.0, -20.0], ["cone", 5.0, -20.4]]: add(d[0], at + Vector2(d[1], d[2]), PI, 0.9 if d[0] == "tree" else 1.0, PAINT[3] if d[0] == "bin" else Color(0.5, 0.33, 0.2))

func _drive(rng: RandomNumberGenerator) -> void:
	for k in 2:
		for i in 9:
			var dir := 1.0 if i % 2 == 0 else -1.0; var kind: String = ["hatch", "van", "pickup", "hatch", "bus", "hatch", "pickup", "van", "hatch"][i]
			var t := add(kind, Vector2(-300.0 + i * 68.0 + rng.randf_range(-12, 12), STREET_Z - k * PITCH - dir * 1.9), PI * 0.5 * dir, 1.0, PAINT[0] if kind == "bus" else PAINT[rng.randi() % PAINT.size()])
			t.vel = Vector2(dir * 9.0, 0); t.moving = true; traffic.append(t)

# ------------------------------------------------------------------------------------ drawing in bulk

func xform(t: Thing) -> Transform3D:
	var b := Basis(Vector3.UP, t.rot)
	if t.tumble != Vector3.ZERO: b = Basis.from_euler(t.tumble) * b
	var f := t.flat_; var w := sin(t.wob * 22.0) * t.wob * 0.12
	return Transform3D(b * Basis.from_scale(Vector3(1.0 + f * 0.35, (1.0 - f * 0.90) * (1.0 + w), 1.0 + f * 0.35) * t.sc), Vector3(t.at.x, t.y + _lift(t), t.at.y))

func _lift(t: Thing) -> float: return (0.45 * t.sc if t.kind.begins_with("rubble") else (0.22 * t.sc if t.kind == "tree" else 0.0)) * (1.0 - t.flat_)

const LEVEL := 100000                               # a thing's slot is level * LEVEL + place in that level's list
func _pack(b: Batch) -> void:
	var n := [0, 0, 0]; var reach := minf(b.reach, view_far); var tiny: float = view_far * 0.0035; var low := not b.mids.is_empty(); var shades := not b.fars.is_empty(); var up2 := cam_up * cam_up; var lod2 := b.lod * b.lod
	for t in b.things:
		t.slot = -1
		if t.r < tiny or (t.home and t.home.state != Building.GONE): continue
		var d := t.at.distance_to(view_from)
		if d > reach + t.hit: continue
		var l := 0
		if shades and d > shade_far + t.hit: l = 2
		elif low and d * d + up2 > lod2: l = 1
		var x := xform(t); var i: int = n[l]
		for v: MultiMeshInstance3D in b.levels[l]:
			v.multimesh.set_instance_transform(i, x)
			if b.custom: v.multimesh.set_instance_custom_data(i, _data(t))
		t.slot = l * LEVEL + i; n[l] += 1
	for l in 3:
		for v: MultiMeshInstance3D in b.levels[l]: v.multimesh.visible_instance_count = n[l]; v.visible = n[l] > 0

func _data(t: Thing) -> Color: return Color(t.tint.r, t.tint.g, t.tint.b, 1.0 if KINDS[t.kind].has("house") or kit.has(t.kind) else 0.0)

func _show(t: Thing, hide := false) -> void:
	if t.slot == -1: return
	var x := Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -50, 0)) if hide else xform(t)
	for v: MultiMeshInstance3D in t.batch.levels[t.slot / LEVEL]: v.multimesh.set_instance_transform(t.slot % LEVEL, x)
	if hide: t.slot = -1

func _room(b: Batch) -> void:                       # more rubble than expected? make space
	if b.things.size() >= b.room(): _grow(b, 60); _pack(b)

# ------------------------------------------------------------------------------------ every frame

func tick(dt: float, w: Weasel, cam: Camera3D, cam_dist: float) -> void:
	var here := w.chain[Weasel.TRUNK]
	view_from = here; view_far = clampf(cam_dist * 9.0, 130.0, 1200.0); cam_up = cam_dist; shade_far = cam_dist * 1.75 + 6.0
	close = around(w.chain[20], w.body_length() * 0.55 + w.unit * 9.0)
	var work := 0
	while work < 110: work += order[turn_].things.size() + 12; _pack(order[turn_]); turn_ = (turn_ + 1) % order.size()       # a little filing every frame
	back_ = (back_ + 1) % backdrop.size(); var v := backdrop[back_]; var c3 := v.custom_aabb; v.visible = Vector2(maxf(absf(here.x - c3.get_center().x) - c3.size.x * 0.5, 0.0), maxf(absf(here.y - c3.get_center().z) - c3.size.z * 0.5, 0.0)).length() < cam_dist * 7.0 + 90.0
	_houses(dt, w, cam)
	_traffic(dt, w)
	var i := active.size() - 1
	while i >= 0: _move(active[i], dt); i -= 1
	for f in flights:
		f.t = minf(f.t + dt / f.d, 1.0); var k: float = f.t * f.t; var x: Transform3D = f.from; var to := w.mouth_pos()
		x.origin = x.origin.lerp(to, k); f.node.multimesh.set_instance_transform(0, Transform3D(x.basis.scaled(Vector3.ONE * (1.0 - k * 0.93)).rotated(Vector3.UP, k * 2.0), x.origin))
		if f.t >= 1.0: f.node.visible = false; if f.has("node2"): f.node2.visible = false
	flights = flights.filter(func(f: Dictionary) -> bool: return f.t < 1.0)

func stir(t: Thing) -> void: if not active.has(t): active.append(t)

func _move(t: Thing, dt: float) -> void:
	t.wob = maxf(t.wob - dt * 1.8, 0.0); t.alarm = maxf(t.alarm - dt, 0.0)
	if t.alarm > 0.0: t.wob = maxf(t.wob, 0.25 * absf(sin(t.alarm * 5.0)))
	if t.y > 0.0 or t.vy > 0.0:
		t.vy -= 42.0 * dt; t.y += t.vy * dt; t.tumble += t.spin * dt
		if t.y <= 0.0:
			t.y = 0.0
			if t.vy < -7.0: t.vy *= -0.32; t.spin *= 0.5
			else: t.vy = 0.0; t.spin = Vector3.ZERO
	elif t.loose and t.vel.length() > 0.3 and t.kind in ["ball", "rubble_a", "rubble_b", "cap", "shoe"]:
		var ax := Vector3(t.vel.y, 0, -t.vel.x); t.tumble = (Basis(ax.normalized(), t.vel.length() * dt / maxf(t.hit, 0.2)) * Basis.from_euler(t.tumble)).get_euler()
	t.at += t.vel * dt; t.vel *= exp(-dt * (0.6 if t.y > 0.05 else 3.0))
	t.at = t.at.clamp(BOUNDS.position, BOUNDS.end); shift(t); _show(t)
	if t.vel.length() < 0.15 and t.y <= 0.0 and t.wob <= 0.0 and t.vy == 0.0 and t.alarm <= 0.0: t.vel = Vector2.ZERO; active.erase(t)

func _houses(dt: float, w: Weasel, cam: Camera3D) -> void:
	promote_wait -= dt
	var here := w.chain[Weasel.TRUNK]; var giant := KINDS.brick.r < w.unit * 2.75
	if promote_wait <= 0.0:
		promote_wait = 0.2; var built := false
		var reach := minf(26.0 + w.unit * 30.0, 66.0)
		for t in houses:
			var d := t.nearest(here).distance_to(here) - t.hit
			if t.home == null and not built and d < reach and (t.kind == "tower" or not giant):
				var b := Building.make(t.kind); b.position = Vector3(t.at.x, 0, t.at.y); b.rotation.y = t.rot; add_child(b); t.home = b; near_houses.append(b); _show(t, true)
				b._mi.set_instance_shader_parameter("tint", Vector3(t.tint.r, t.tint.g, t.tint.b)); building_ready.emit(b); built = true; promote_wait = 0.03          # one at a time, no hiccups
			elif t.home and not t.home.touched and (d > reach * 1.35 or (giant and t.kind != "tower")): near_houses.erase(t.home); t.home.queue_free(); t.home = null; _pack(t.batch)
	var eye := cam.global_position; var foc := w.head_pos()
	for b in near_houses:
		var box := b.transform * b.box
		var inside := eye.distance_to(b.position) < 75.0 + b.height
		b.look(inside, box.grow(w.unit * 9.0).intersects_segment(eye, foc) != null and b.state == Building.STAND, garden)
		b.tick(dt, garden)
	for i in range(near_houses.size() - 1, -1, -1):
		if near_houses[i].state == Building.GONE:
			var b := near_houses[i]; near_houses.remove_at(i)
			for t in houses:
				if t.home == b: t.home = null; remove(t); break
			b.queue_free()

func _traffic(dt: float, w: Weasel) -> void:
	var here := w.chain[Weasel.TRUNK]; var scary := w.unit > 0.24
	for t in traffic:
		if t.flat_ > 0.0: continue
		var dir := signf(t.along.x); var want := 9.5; var d := here - t.at; var ahead := d.x * dir; var gap := absf(d.y) < 5.0 + w.radius()
		if scary and d.length() < 34.0 + w.unit * 22.0:                      # pedal to the floor, whichever way is "away"
			want = 24.0 if ahead < 0.0 else -17.0
			if t.alarm <= -3.0 and d.length() < 26.0 + w.unit * 14.0: Sfx.play_at("horn%d" % randi_range(1, 2), Vector3(t.at.x, 1, t.at.y), -5.0); t.alarm = 0.0
		elif gap and ahead > 0.0 and ahead < 13.0 + w.body_length():
			want = 0.0
			if t.alarm <= -2.5: Sfx.play_at("horn%d" % randi_range(1, 2), Vector3(t.at.x, 1, t.at.y), -7.0); t.alarm = 0.0
		for o in traffic:                                                    # mind the car in front
			if o != t and absf(o.at.y - t.at.y) < 1.0 and signf(o.along.x) == dir:
				var q := (o.at.x - t.at.x) * dir
				if q > 0.0 and q < o.half + t.half + 7.0: want = minf(want, maxf(o.vel.x * dir - 1.0, 0.0))
		t.alarm -= dt; t.wob = 0.0
		t.vel.x = move_toward(t.vel.x, want * dir, dt * (26.0 if want < 1.0 else 11.0)); t.vel.y = 0.0; t.at.x += t.vel.x * dt
		if absf(t.at.x) > 322.0: t.at.x = -signf(t.at.x) * 321.0
		shift(t); _show(t)

# ------------------------------------------------------------------------------------ being eaten, squashed and scattered

## Whisks a thing off the street and into his mouth.
func fly(t: Thing, secs := 0.14) -> void:
	var x := xform(t); var data := _data(t); var b := t.batch; remove(t)
	var f := {"t": 0.0, "d": secs, "from": x}
	for i in b.views.size():
		var n := flight_nodes[flight_i]; flight_i = (flight_i + 1) % flight_nodes.size(); n.multimesh.mesh = b.views[i].multimesh.mesh; n.material_override = b.views[i].material_override; n.multimesh.set_instance_custom_data(0, data); n.multimesh.set_instance_transform(0, x); n.visible = true
		if i == 0: f.node = n
		else: flights.append({"t": 0.0, "d": secs, "from": x, "node": n})
	flights.append(f)

func squash(t: Thing) -> void:
	if t.flat_ > 0.0: return
	t.flat_ = 1.0; t.vel = Vector2.ZERO; t.alarm = 0.0; t.r *= 0.9; traffic.erase(t); _show(t)

func shove(t: Thing, v: Vector2, hop := 0.0) -> void:
	t.vel = v; t.vy = maxf(t.vy, hop); t.y = maxf(t.y, 0.02 if hop > 0.0 else 0.0); t.wob = 1.0
	if hop > 0.0: t.spin = Vector3(randf_range(-6, 6), randf_range(-3, 3), randf_range(-6, 6))
	stir(t)

func drop(kind: String, at: Vector3, sc: float, v: Vector3, tint := Color.WHITE) -> Thing:
	var t := add(kind, Vector2(at.x, at.z), randf() * TAU, sc, tint); t.y = maxf(at.y, 0.05); t.vel = Vector2(v.x, v.z); t.vy = v.y; t.spin = Vector3(randf_range(-7, 7), randf_range(-4, 4), randf_range(-7, 7)); stir(t)
	_room(t.batch); var b := t.batch
	var n := b.views[0].multimesh.visible_instance_count
	if t.slot == -1 and n < b.room() and t.at.distance_to(view_from) < b.reach:
		for q in b.views: q.visible = true; q.multimesh.visible_instance_count = n + 1; q.multimesh.set_instance_custom_data(n, _data(t))
		t.slot = n; _show(t)
	return t

## Pushes a small round thing (a person, a mouse) out of walls, fences and parked cars.
func push_out(p: Vector2, r: float) -> Vector2:
	var a := Vector2i(((p - Vector2.ONE * 4.0) / HASH).floor()); var b := Vector2i(((p + Vector2.ONE * 4.0) / HASH).floor())
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			var l: Variant = hash_.get(Vector2i(x, y))
			if l == null: continue
			for t: Thing in l:
				if t.flat_ > 0.0 or t.y > 1.0 or t.kind == "pool" or KINDS[t.kind].has("house"): continue
				var q := p - t.nearest(p); var m := t.hit + r
				if q.length() < m and q.length() > 0.001: p += q.normalized() * (m - q.length())
	var near: Variant = lots.get(Vector2i((p / 32.0).floor()))
	if near != null:
		for l: Array in near:
			if l[0].gone: continue
			var q: Vector2 = p - l[1]; var h: Vector2 = l[2] + Vector2.ONE * (r - 0.8)
			if absf(q.x) < h.x and absf(q.y) < h.y:
				if h.x - absf(q.x) < h.y - absf(q.y): p.x = l[1].x + signf(q.x) * h.x
				else: p.y = l[1].y + signf(q.y) * h.y
	return p.clamp(BOUNDS.position, BOUNDS.end)
