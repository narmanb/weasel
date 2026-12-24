class_name Weasel
extends Node3D
## The star. Owns growth, movement, the live spine, fat physics, gait and face.
## The node itself only translates; all posing is written into shader arrays each frame.

signal ate(food: Node3D, tier_up: bool)
signal bumped(strength: float, at: Vector3)
signal bit_self(at: Vector3)
signal stepped(strength: float)
signal gulped

const NODES := 60
const TAIL := 14                # nodes 0..13 are tail, 14 is the rump
const TRUNK := 39
const HEAD := TAIL + TRUNK      # node index of the head joint
const HEAD_Z := 8.4
const TAIL_LEN := 5.4
const ROLLS := 9
const BASE_UNIT := 0.10

const TIERS := ["Lean", "Snacky", "Chunky", "Chonky", "Absolute Unit", "Mega Chonk", "Chonkosaurus", "Road Hazard", "Planning Violation", "Public Emergency", "Natural Disaster", "CHONKZILLA"]
const TIER_AT := [0.0, 0.10, 0.24, 0.40, 0.57, 0.76, 0.95, 1.28, 1.60, 2.00, 2.40, 2.75]

@export var shells := 18

# ---- growth ----
var size := 0.0                 # 0 lean .. 1 Chonkosaurus .. beyond: simply bigger
var size_shown := 0.0
var fat := 0.0                  # 0..1, shown
var unit := BASE_UNIT
var girth := 1.0
var stretch := 1.0
var mass := 0.45

# ---- movement ----
var ground := 0.0
var steer := Vector2.ZERO       # world xz, length 0..1
var sprint := false
var yaw := 0.0
var yaw_rate := 0.0
var vel := Vector2.ZERO
var speed := 0.0
var health := 1.0
var stun := 0.0
var hop := 0.0
var hop_v := 0.0
var bounds := 1e9

# ---- spine ----
var chain := PackedVector2Array()       # 40 trunk points on the ground plane, rump..head
var pts := PackedVector3Array()         # posed spine, relative to this node
var prev_pts := PackedVector3Array()
var node_v := PackedVector3Array()
var node_a := PackedVector3Array()
var quats: Array[Quaternion] = []
var jig := PackedVector3Array()
var jig_v := PackedVector3Array()
var pulse := PackedFloat32Array()
var pulse_v := PackedFloat32Array()
var tail_p := PackedVector3Array()
var tail_v := PackedVector3Array()
var roll_w := PackedFloat32Array()      # current roll widths
var roll_t := PackedFloat32Array()      # where they are drifting to
var roll_v := PackedFloat32Array()
var roll_d := PackedFloat32Array()      # depth variation
var roll_dt := PackedFloat32Array()
var gulps: Array[Vector2] = []          # x = position 0..1 down the body, y = size
var wrigglers: Array[Vector2] = []      # neighbours on their way down: x = position, y = when they started kicking
var phase := 0.0
var breath := 0.0
var time := 0.0

# ---- face ----
var jaw := 0.0
var jaw_target := 0.0
var chew := 0.0
var bite_t := 0.0
var blink := 0.0
var blink_in := 2.0
var look := Vector2.ZERO
var look_target := Vector2.ZERO
var look_in := 1.0
var mood_happy := 0.0
var mood_angry := 0.0
var mood_scared := 0.0
var head_yaw := 0.0
var head_pitch := 0.0
var head_roll := 0.0
var lunge := 0.0
var snap_target: Node3D = null
var ear := Vector2.ZERO
var ear_v := Vector2.ZERO
var ear_twitch := 3.0
var sniff := 0.0
var idle := 0.0
var stand := 0.0                # periscope: up on the hind legs for a look around
var stand_v := 0.0
var glance := 0.0

var skin_mat: ShaderMaterial
var fur_mat: ShaderMaterial
var body: MeshInstance3D
var fur: MultiMeshInstance3D
var head: Node3D
var jaw_node: Node3D
var eye_mats: Array[ShaderMaterial] = []
var whisker_mat: ShaderMaterial
var head_basis := Basis()

var _p := PackedVector4Array(); var _q := PackedVector4Array(); var _j := PackedVector4Array()
var _r := PackedVector4Array(); var _k := PackedVector4Array()
var _legs: Array[Transform3D] = []
var _rest_z := PackedFloat32Array()
var _prof := PackedFloat32Array()

const FRONT := [Vector3(0.60, -0.30, 6.05), Vector3(0.74, -0.98, 5.70), Vector3(0.74, -1.62, 5.92), Vector3(0.74, -1.95, 6.18)]
const BACK := [Vector3(0.55, -0.10, 1.30), Vector3(0.84, -0.86, 1.95), Vector3(0.78, -1.52, 1.10), Vector3(0.78, -1.95, 1.50)]

# ------------------------------------------------------------------------------ growth curves

static func girth_at(s: float) -> float:
	return 1.0 + 3.05 * pow(clampf(s, 0.0, 1.0), 0.95)

static func stretch_at(s: float) -> float:
	return 1.0 + 0.92 * (1.0 - pow(1.0 - clampf(s, 0.0, 1.0), 1.7))   # length slows down first

static func unit_at(s: float) -> float:
	return BASE_UNIT * pow(3.5, clampf(s, 0.0, 1.0)) * exp(maxf(s - 1.0, 0.0) * 1.6)

static func mass_at(s: float) -> float:
	var g := girth_at(s)
	var vol := 24.0 * (0.12 + 0.88 * g * g) * stretch_at(s) + 7.0
	return 0.45 * vol / 31.0 * pow(unit_at(s) / BASE_UNIT, 3.0)

static func size_for_mass(m: float) -> float:
	var lo := 0.0
	var hi := 14.0
	for i in 40:
		var mid := (lo + hi) * 0.5
		if mass_at(mid) < m: lo = mid
		else: hi = mid
	return lo

static func tier_for(s: float) -> int:
	var t := 0
	for i in TIER_AT.size():
		if s >= TIER_AT[i]: t = i
	return t

func tier() -> int: return tier_for(size)
func body_length() -> float: return unit * (HEAD_Z * stretch + 2.5)
func radius() -> float: return unit * girth
func mouth_pos() -> Vector3: return global_position + pts[HEAD] + head_basis * Vector3(0, -0.25, 1.9) * unit
func head_pos() -> Vector3: return global_position + pts[HEAD] + head_basis * Vector3(0, 0.1, 1.0) * unit
func node_pos(i: int) -> Vector3: return global_position + pts[i]
func forward() -> Vector2: return Vector2(sin(yaw), cos(yaw))

func set_size(s: float, instant := false) -> void:
	size = maxf(s, 0.0)
	mass = mass_at(size)
	if instant:
		size_shown = size

func gain_mass(kg: float) -> bool:
	var t := tier()
	mass += kg
	size = size_for_mass(mass)
	return tier() > t

# ------------------------------------------------------------------------------------- set-up

func _ready() -> void:
	chain.resize(TRUNK + 1)
	pts.resize(NODES); prev_pts.resize(NODES); node_v.resize(NODES); node_a.resize(NODES)
	jig.resize(NODES); jig_v.resize(NODES)
	pulse.resize(NODES); pulse_v.resize(NODES)
	tail_p.resize(TAIL); tail_v.resize(TAIL)
	for i in TAIL: tail_p[i] = Vector3(0, 0, -0.04 * (TAIL - i))
	quats.resize(NODES); quats.fill(Quaternion.IDENTITY)
	_p.resize(NODES); _q.resize(NODES); _j.resize(NODES); _r.resize(NODES); _k.resize(NODES)
	_legs.resize(12)
	_rest_z.resize(NODES); _prof.resize(NODES)
	for i in NODES:
		_rest_z[i] = -TAIL_LEN + TAIL_LEN * i / float(TAIL) if i < TAIL else (i - TAIL) * HEAD_Z / TRUNK
		_prof[i] = _girth_profile(_rest_z[i])
	roll_w.resize(ROLLS); roll_t.resize(ROLLS); roll_v.resize(ROLLS); roll_d.resize(ROLLS); roll_dt.resize(ROLLS)
	shift_rolls(1.0)
	for i in ROLLS:
		roll_w[i] = roll_t[i]; roll_d[i] = roll_dt[i]
	_build_visuals()
	place(Vector2.ZERO, 0.0)

static func _girth_profile(z: float) -> float:
	# where the fat lives: spread all along the body, never one pot belly, never a skinny neck
	var k := [[-5.4, 0.05], [-1.2, 0.06], [-0.77, 0.10], [-0.39, 0.52], [0.0, 1.10], [0.4, 1.12], [1.0, 1.08], [1.9, 1.08], [3.3, 0.94], [4.6, 1.02], [5.8, 1.06], [6.7, 0.90], [7.4, 0.70], [8.0, 0.46], [8.4, 0.31], [9.0, 0.20], [10.0, 0.15]]
	for i in k.size() - 1:
		if z <= k[i + 1][0]:
			var t := smoothstep(k[i][0], k[i + 1][0], z)
			return lerpf(k[i][1], k[i + 1][1], lerpf((z - k[i][0]) / (k[i + 1][0] - k[i][0]), t, 0.5))
	return 0.15

static var _strands: ImageTexture3D
static func strand_volume() -> ImageTexture3D:
	if _strands == null:
		var raw := FileAccess.get_file_as_bytes("res://assets/weasel/strands.bin")
		var n := 96
		var at := 0
		var imgs: Array[Image] = []
		while true:
			for z in n:
				imgs.append(Image.create_from_data(n, n, false, Image.FORMAT_RG8, raw.slice(at, at + n * n * 2)))
				at += n * n * 2
			if n == 1: break
			n = maxi(n >> 1, 1)
		_strands = ImageTexture3D.new()
		_strands.create(Image.FORMAT_RG8, 96, 96, 96, true, imgs)
	return _strands

func _build_visuals() -> void:
	var mesh: ArrayMesh = load("res://assets/weasel/weasel.res")
	var strands := strand_volume()
	skin_mat = ShaderMaterial.new()
	skin_mat.shader = load("res://shaders/weasel_fur.gdshader")
	skin_mat.set_shader_parameter("strands", strands)
	fur_mat = skin_mat.duplicate()
	var box := AABB(Vector3.ONE * -500.0, Vector3.ONE * 1000.0)
	body = MeshInstance3D.new()
	body.mesh = mesh; body.material_override = skin_mat; body.custom_aabb = box
	add_child(body)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = load("res://assets/weasel/coat.res")
	fur = MultiMeshInstance3D.new()
	fur.multimesh = mm; fur.material_override = fur_mat; fur.custom_aabb = box
	fur.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fur)
	set_shells(shells)
	head = Node3D.new(); add_child(head)
	jaw_node = Node3D.new(); head.add_child(jaw_node)
	jaw_node.position = Vector3(0, -0.26, 0.95)
	var ball := SphereMesh.new()
	ball.radius = 1.0; ball.height = 2.0; ball.radial_segments = 40; ball.rings = 28
	for sx: float in [1.0, -1.0]:
		var e := MeshInstance3D.new()
		e.mesh = ball
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/weasel_eye.gdshader")
		m.set_shader_parameter("side", sx)
		e.material_override = m
		eye_mats.append(m)
		var z := Vector3(0.55 * sx, 0.10, 0.83).normalized()
		var x := Vector3.UP.cross(z).normalized()
		e.transform = Transform3D(Basis(x, z.cross(x), z).scaled(Vector3.ONE * 0.268), Vector3(0.50 * sx, 0.37, 1.60))
		head.add_child(e)
	_build_mouth()
	_build_whiskers()

func _build_mouth() -> void:
	var parts: Dictionary = load("res://assets/weasel/mouth.res").get_meta("parts")
	var up := MeshInstance3D.new(); up.mesh = parts["teeth_up"]; up.material_override = _teeth_mat()
	head.add_child(up)
	var lo := MeshInstance3D.new(); lo.mesh = parts["teeth_lo"]; lo.material_override = _teeth_mat()
	jaw_node.add_child(lo)
	var t := MeshInstance3D.new(); t.mesh = parts["tongue"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.86, 0.36, 0.38); m.roughness = 0.35
	m.rim_enabled = true; m.rim = 0.4
	t.material_override = m
	jaw_node.add_child(t)
	for n in [up, lo, t]: n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _teeth_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.98, 0.94, 0.85); m.roughness = 0.25
	return m

func _build_whiskers() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new(); rng.seed = 11
	var vi := 0
	for sx: float in [1.0, -1.0]:
		for i in 9:
			var row := i % 3
			var col := i / 3
			var root := Vector3(sx * (0.27 + 0.03 * col), -0.06 - 0.075 * row, 2.18 - 0.10 * col)
			var dir := Vector3(sx * (0.95 + rng.randf() * 0.1), 0.30 - 0.24 * row + rng.randf_range(-0.05, 0.05), 0.10 - 0.30 * col).normalized()
			var ln := 0.95 + 0.30 * col + rng.randf_range(-0.12, 0.12)
			const SEG := 7
			for s in SEG + 1:
				var t := s / float(SEG)
				var c := root + dir * ln * t + Vector3(0, -0.20 * t * t * ln, -0.26 * t * t * ln)
				var tang := (dir + Vector3(0, -0.40 * t, -0.52 * t)).normalized()
				for e: float in [-1.0, 1.0]:
					st.set_normal(tang)
					st.set_uv(Vector2(t, e))
					st.set_uv2(Vector2(rng.randf(), sx))
					st.add_vertex(c)
				if s < SEG:
					for k in [0, 1, 2, 2, 1, 3]: st.add_index(vi + k)
				vi += 2
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	whisker_mat = ShaderMaterial.new()
	whisker_mat.shader = load("res://shaders/whisker.gdshader")
	mi.material_override = whisker_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 5.0
	head.add_child(mi)

func set_shells(n: int) -> void:
	shells = n
	var mm := fur.multimesh
	mm.instance_count = n
	for i in n: mm.set_instance_transform(i, Transform3D())
	skin_mat.set_shader_parameter("shell_count", float(n))
	fur_mat.set_shader_parameter("shell_count", float(n))
	fur_mat.set_shader_parameter("shell_first", 1.0)

func place(at: Vector2, dir: float) -> void:
	yaw = dir
	size_shown = size
	_apply_size()
	var f := forward()
	var d := unit * HEAD_Z * stretch / TRUNK
	for j in TRUNK + 1: chain[j] = at - f * d * (TRUNK - j)
	vel = Vector2.ZERO; speed = 0.0
	for i in NODES:
		jig[i] = Vector3.ZERO; jig_v[i] = Vector3.ZERO; node_a[i] = Vector3.ZERO; pulse[i] = 0.0; pulse_v[i] = 0.0
	global_position = Vector3(chain[20].x, 0.0, chain[20].y)
	_pose(0.0)
	for i in TAIL: tail_p[i] = global_position + pts[TAIL] + Vector3(-f.x, 0.05, -f.y) * unit * 0.4 * (TAIL - i); tail_v[i] = Vector3.ZERO
	_pose(0.0)
	for i in NODES: prev_pts[i] = pts[i] + global_position; node_v[i] = Vector3.ZERO
	for i in 40: _step_tail(1.0 / 60.0)
	_pose(0.0)
	for i in NODES: prev_pts[i] = pts[i] + global_position
	_upload()

func shift_rolls(amount: float) -> void:
	for i in ROLLS:
		roll_t[i] = (1.24 if i % 2 == 0 else 0.84) * (1.0 + randf_range(-0.30, 0.30) * amount)
		roll_dt[i] = 1.0 + randf_range(-0.22, 0.22) * amount

func _apply_size() -> void:
	fat = clampf(size_shown, 0.0, 1.0)
	unit = unit_at(size_shown)
	girth = girth_at(size_shown)
	stretch = stretch_at(size_shown)

# -------------------------------------------------------------------------------------- frame

func advance(dt: float) -> void:
	# small even steps keep the springs calm on slow and fast screens alike
	dt = minf(dt, 0.06)
	var n := ceili(dt * 70.0)
	for i in n: step(dt / n, i == n - 1)

func step(dt: float, draw := true) -> void:
	time += dt
	size_shown += (size - size_shown) * (1.0 - exp(-dt * 3.2))
	_apply_size()
	_move(dt)
	_step_rolls(dt)
	_step_face(dt)
	global_position = Vector3(chain[20].x, 0.0, chain[20].y)
	_pose(dt)
	_step_tail(dt)
	_step_fat(dt)
	if draw: _upload()

func cruise() -> float: return unit * lerpf(38.0, 25.0, fat)
func turn_rate() -> float: return lerpf(9.0, 4.8, smoothstep(0.0, 0.8, fat)) * (0.62 if sprint else 1.0)

func _move(dt: float) -> void:
	stun = maxf(stun - dt, 0.0)
	var want := steer if stun <= 0.0 else Vector2.ZERO
	var mag := minf(want.length(), 1.0)
	var old := yaw
	var dig := 1.0   # brakes into hard turns, or he'd circle a snack forever just out of reach
	if mag > 0.05:
		var diff := wrapf(atan2(want.x, want.y) - yaw, -PI, PI)
		var rate := turn_rate() * clampf(absf(diff) * 3.2, 0.0, 1.0)
		yaw += clampf(diff, -rate * dt, rate * dt)
		var off := maxf(absf(diff), absf(vel.angle_to(want)) if vel.length() > cruise() * 0.2 else 0.0)   # facing or skidding the wrong way
		dig = lerpf(1.0, 0.28, smoothstep(0.5 if sprint else 0.7, 1.5, off))
	yaw_rate = lerpf(yaw_rate, wrapf(yaw - old, -PI, PI) / maxf(dt, 1e-4), 1.0 - exp(-dt * 14.0))
	var top := cruise() * (1.62 if sprint else 1.0) * mag * dig
	speed = move_toward(speed, top, cruise() * (4.5 if top > speed else 3.6) * dt)
	var goal := forward() * speed
	var grip := lerpf(22.0, 8.0, fat) * (0.45 if sprint else 1.0)   # momentum: fat + fast = drift
	if stun > 0.0: grip = 2.2
	vel = vel.lerp(goal, 1.0 - exp(-dt * grip))
	var h := chain[TRUNK] + vel * dt
	h = h.clamp(Vector2.ONE * -bounds, Vector2.ONE * bounds)
	chain[TRUNK] = h
	hop_v -= unit * 160.0 * dt
	hop += hop_v * dt
	if hop < 0.0:
		if hop_v < -unit * 12.0: _land(-hop_v / unit)
		hop = 0.0; hop_v = 0.0
	_follow()

func _follow() -> void:
	# the body is towed along behind the head, but fat only bends so far
	var d := unit * HEAD_Z * stretch / TRUNK
	var dir := forward()
	for j in range(TRUNK - 1, -1, -1):
		var v := chain[j + 1] - chain[j]
		var a := v.normalized() if v.length_squared() > 1e-10 else dir
		var r := unit * lerpf(1.0, girth, _prof[j + TAIL]) * 1.02
		var lim := 1.15 if j == TRUNK - 1 else d / r
		var ang := dir.angle_to(a)
		if absf(ang) > lim: a = dir.rotated(clampf(ang, -lim, lim))
		chain[j] = chain[j + 1] - a * d
		dir = a

func bounce(normal: Vector2, power := 1.0) -> void:
	var v := vel.length()
	vel = vel.bounce(normal) if vel.dot(normal) < 0.0 else vel
	vel = (vel.normalized() + normal * 0.8).normalized() * maxf(v * 0.75, cruise() * 0.6) * power
	speed *= 0.2
	stun = 0.26
	hop_v = unit * lerpf(20.0, 15.0, fat)
	for i in range(TAIL, HEAD + 1):
		pulse_v[i] += (2.6 if i > 40 else 1.5) * (0.35 + fat)
		jig_v[i] += Vector3(randf_range(-1, 1), 1.0, 0) * unit * girth * 3.0 * fat
	mood_scared = 1.0
	shift_rolls(0.6)

## Nose met something soft: a ripple and a hiccup in his stride.
func boop() -> void:
	speed *= 0.8; vel *= 0.8
	for i in range(HEAD - 10, HEAD + 1): pulse_v[i] += 0.7

func _land(v: float) -> void:
	for i in range(TAIL, HEAD + 1): pulse_v[i] += v * 0.07 * (0.2 + fat)
	stepped.emit(clampf(v * 0.05, 0.0, 1.0))

# ------------------------------------------------------------------------------------ the fat

func _step_rolls(dt: float) -> void:
	for i in ROLLS:
		roll_v[i] += ((roll_t[i] - roll_w[i]) * 60.0 - roll_v[i] * 5.0) * dt
		roll_w[i] += roll_v[i] * dt
		roll_d[i] += (roll_dt[i] - roll_d[i]) * (1.0 - exp(-dt * 4.0))
	var g := 0
	while g < gulps.size():
		gulps[g].x += dt * 1.55
		if gulps[g].x > 1.1: gulps.remove_at(g)
		else: g += 1
	for i in range(wrigglers.size() - 1, -1, -1):
		wrigglers[i] += Vector2(0.62, 1.0) * dt
		if wrigglers[i].x > 1.0: wrigglers.remove_at(i)

func swallow(amount: float) -> void:
	gulps.append(Vector2(0.0, clampf(amount, 0.10, 0.55)))
	shift_rolls(1.0)
	gulped.emit()

func _step_fat(dt: float) -> void:
	# every slice of the body is a soft mass on a spring, coupled to its neighbours. Bigger = slower + heavier.
	if dt <= 0.0: return
	var hz := lerpf(4.0, 1.45, smoothstep(0.0, 1.0, fat)) / (1.0 + 0.25 * maxf(size_shown - 1.0, 0.0))
	var w := TAU * hz
	var damp := 2.0 * lerpf(0.22, 0.10, fat) * w
	var gain := smoothstep(0.03, 0.55, fat) * 1.15
	var lim := unit * girth * 0.40
	var link := w * w * 1.6
	var pw := w * 1.45
	var o := global_position
	var tw := absf(yaw_rate) / 5.0
	var turn_gain := 0.45 + 1.05 * clampf(tw, 0.0, 1.0)
	var old := jig.duplicate()
	var oldp := pulse.duplicate()
	for i in range(TAIL - 2, NODES):
		var wp := pts[i] + o
		var v := (wp - prev_pts[i]) / dt
		var a := (v - node_v[i]) / dt
		node_v[i] = v
		prev_pts[i] = wp
		node_a[i] = node_a[i].lerp(a.limit_length(unit * 900.0), 0.30)     # soft force, never a spike
		var la := quats[i].inverse() * node_a[i]
		la.x *= turn_gain; la.y *= 0.55; la.z *= 0.30
		var a0 := old[maxi(i - 1, TAIL - 2)]
		var a1 := old[mini(i + 1, NODES - 1)]
		var acc := -old[i] * w * w - jig_v[i] * damp + (a0 + a1 - old[i] * 2.0) * link - la * gain
		jig_v[i] += acc * dt
		var n := old[i] + jig_v[i] * dt
		var ln := n.length()
		if ln > lim * 0.5:
			var soft := lim * 0.5 + lim * 0.5 * (1.0 - exp(-(ln - lim * 0.5) / (lim * 0.5)))
			n *= soft / ln
		jig[i] = n
		var pa := -oldp[i] * pw * pw - pulse_v[i] * damp * 1.3 + (oldp[maxi(i - 1, TAIL)] + oldp[mini(i + 1, HEAD)] - 2.0 * oldp[i]) * link * 2.2
		pulse_v[i] += pa * dt
		pulse[i] = clampf(oldp[i] + pulse_v[i] * dt, -0.16, 0.20)

func _step_tail(dt: float) -> void:
	if dt <= 0.0: return
	var d := unit * TAIL_LEN / TAIL * (1.0 + 0.25 * fat)
	var root := global_position + pts[TAIL]
	var back := -(quats[TAIL] * Vector3.BACK)          # +Z is forwards in sculpt space
	var prev := root
	var sway := sin(phase * TAU * 1.0 - 0.6) * 0.16 + sin(time * 1.7) * 0.10 * (1.0 - clampf(speed / cruise(), 0.0, 1.0))
	var side := quats[TAIL] * Vector3.RIGHT
	var dir := (back + Vector3.UP * lerpf(0.10, 0.42, fat)).normalized()
	for i in range(TAIL - 1, -1, -1):
		var t := (TAIL - i) / float(TAIL)
		dir = (dir + (side * sway * 0.35 + Vector3.UP * lerpf(0.055, 0.02, t)) ).normalized()
		var goal := prev + dir * d
		tail_v[i] += (goal - tail_p[i]) * lerpf(900.0, 260.0, t) * dt
		tail_v[i] *= exp(-dt * lerpf(26.0, 13.0, t))
		tail_p[i] += tail_v[i] * dt
		var v := tail_p[i] - prev
		tail_p[i] = prev + v.normalized() * d
		tail_p[i].y = maxf(tail_p[i].y, ground + unit * 0.35)
		prev = tail_p[i]

# --------------------------------------------------------------------------------------- pose

func _axis_height() -> float:
	var a := 2.12 * (1.0 + 0.10 * fat)
	var b := girth * 0.93
	var k := 0.5
	var h := maxf(k - absf(a - b), 0.0) / k
	return unit * (maxf(a, b) + h * h * k * 0.25)

func _pose(dt: float) -> void:
	var o := global_position
	var run := clampf(speed / cruise(), 0.0, 1.7)
	var lean := 1.0 - smoothstep(0.05, 0.42, fat)
	# gait clock: real stride when slow, then a flat-out scurry that gets heavier with weight
	var reach := unit * lerpf(1.25, 1.5, fat)
	var fmax := lerpf(4.3, 2.35, smoothstep(0.0, 1.0, fat)) * (1.25 if sprint else 1.0)
	var freq := minf(speed / (reach * 3.2), fmax)
	if speed < 0.2 * cruise() and absf(yaw_rate) > 0.6: freq = maxf(freq, 1.2)
	var before := phase
	phase += freq * dt
	if fat > 0.2 and floorf(before * 2.0) != floorf(phase * 2.0) and run > 0.1:
		var at := HEAD - 8 if int(floorf(phase * 2.0)) % 2 == 0 else TAIL + 5
		for i in range(maxi(at - 6, TAIL), mini(at + 6, HEAD)): pulse_v[i] += 0.10 * fat * minf(run, 1.0)
		stepped.emit(clampf(fat * 0.55, 0.0, 1.0))
	breath += dt * lerpf(2.2, 1.1, fat) * (1.0 + run * 0.8)
	var ax := _axis_height()
	var bound := lean * minf(run, 1.3) * unit
	var waddle := smoothstep(0.08, 0.5, fat) * minf(run, 1.0)
	var ph := phase * TAU
	var head_dip := lunge * unit * lerpf(1.35, 0.9, fat)
	for j in TRUNK + 1:
		var i := j + TAIL
		var t := j / float(TRUNK)
		var z := _rest_z[i]
		var mid := sin(PI * clampf(t * 1.04, 0.0, 1.0))
		var y := ax + hop
		y += unit * 0.42 * lean * sin(PI * clampf((t - 0.02) / 0.62, 0.0, 1.0)) * 0.55           # relaxed arch
		y += bound * 0.95 * mid * (0.10 + 0.90 * sin(ph - t * 2.6 + 0.6))                        # weasel bounding
		y += bound * 0.20 * sin(ph - 0.4)
		var neck := smoothstep(5.9, 8.4, z)
		y += neck * (unit * lerpf(0.62, 0.55 * girth * 0.35, fat) - head_dip)
		y += sin(breath * TAU * 0.5 - t) * unit * 0.018 * girth
		y += waddle * unit * girth * 0.028 * sin(ph * 2.0 - t * 3.0)
		var p := Vector3(chain[j].x, y, chain[j].y)
		var a := chain[maxi(j - 1, 0)]
		var b := chain[mini(j + 1, TRUNK)]
		var f2 := (b - a).normalized()
		var side := Vector3(f2.y, 0, -f2.x)
		p += side * waddle * unit * girth * 0.075 * sin(ph - t * 2.7) * (1.0 - 0.55 * neck)
		pts[i] = p - o
	if stand > 0.01: _rear_up()
	for i in TAIL: pts[i] = tail_p[i] - o
	# head
	var hf := forward()
	var hy := yaw + head_yaw
	var fwd := Vector3(sin(hy) * cos(head_pitch), sin(head_pitch), cos(hy) * cos(head_pitch))
	var hx := Vector3.UP.cross(fwd).normalized()
	head_basis = Basis(hx, fwd.cross(hx), fwd) * Basis(Vector3.BACK, head_roll - waddle * 0.05 * sin(ph - 2.2))
	pts[HEAD] += Vector3(hf.x, 0, hf.y) * lunge * unit * 0.9
	pts[HEAD - 1] += Vector3(hf.x, 0, hf.y) * lunge * unit * 0.55
	pts[HEAD - 2] += Vector3(hf.x, 0, hf.y) * lunge * unit * 0.25
	for i in range(HEAD + 1, NODES): pts[i] = pts[HEAD] + head_basis.z * unit * (HEAD_Z / TRUNK) * (i - HEAD)
	# frames
	var last := Quaternion.IDENTITY
	for i in NODES:
		var f := (pts[mini(i + 1, NODES - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var up := Vector3.UP
		if absf(f.y) > 0.92: up = quats[i] * Vector3.UP
		var x := up.cross(f).normalized()
		var b := Basis(x, f.cross(x), f)
		if i >= TAIL and i <= HEAD:
			var t := (i - TAIL) / float(TRUNK)
			var tw := waddle * 0.085 * sin(ph - t * 2.7 - 0.5)
			tw -= clampf(yaw_rate * 0.035, -0.16, 0.16) * minf(run, 1.0)          # leans into turns
			b = b * Basis(Vector3.BACK, tw)
		var q := b.get_rotation_quaternion()
		if i > HEAD - 7:
			q = q.slerp(head_basis.get_rotation_quaternion(), smoothstep(HEAD - 7, HEAD + 2, i))
		if q.dot(last) < 0.0: q = -q
		quats[i] = q
		last = q
	_pose_legs(ph, run)

func _rear_up() -> void:
	# lift everything ahead of the hips; the fatter he is, the less far he gets
	var from := TAIL + 9
	var amt := stand * lerpf(1.22, 0.46, smoothstep(0.0, 0.7, fat)) + (sin(time * 7.0) * 0.02 * fat * stand)
	var was := pts.duplicate()
	for i in range(from + 1, HEAD + 1):
		var t := (i - from) / float(HEAD - from)
		var ang := amt * smoothstep(0.0, 0.45, t) * (1.0 - 0.45 * smoothstep(0.75, 1.0, t))
		var seg := was[i] - was[i - 1]
		var side := Vector3.UP.cross(Vector3(seg.x, 0, seg.z)).normalized()
		pts[i] = pts[i - 1] + seg.rotated(side, -ang)

func _leg_basis(d: Vector3, pole: Vector3) -> Basis:
	var y := d.normalized()
	var z := (pole - y * pole.dot(y)).normalized()
	return Basis(y.cross(z), y, z)

func _bone(a0: Vector3, d0: Vector3, p0: Vector3, a1: Vector3, d1: Vector3, p1: Vector3, sc: float, thick: float) -> Transform3D:
	var m := _leg_basis(d1, p1) * Basis.from_scale(Vector3(sc * thick, sc, sc * thick)) * _leg_basis(d0, p0).transposed()
	return Transform3D(m, a1 - m * a0)

func _pose_legs(ph: float, run: float) -> void:
	var ls := unit * lerpf(1.0, 1.22, fat)
	var lean := 1.0 - smoothstep(0.05, 0.42, fat)
	for id in 4:
		var is_front := id < 2
		var sx := 1.0 if id % 2 == 0 else -1.0
		var rest: Array = FRONT if is_front else BACK
		var h0: Vector3 = rest[0]; var k0: Vector3 = rest[1]; var a0: Vector3 = rest[2]; var p0: Vector3 = rest[3]
		var ni := TAIL + h0.z / HEAD_Z * TRUNK
		var i := int(ni)
		var c := pts[i].lerp(pts[i + 1], ni - i)
		var q := quats[i].slerp(quats[i + 1], ni - i)
		var off := Vector2(h0.x, h0.y).lerp(Vector2(0.70, -0.52) * girth, smoothstep(0.0, 0.5, fat))
		var hip := c + q * Vector3(off.x * sx * unit, off.y * unit, 0) + q * jig[i] * 0.35
		var f := q * Vector3.BACK; f.y = 0.0; f = f.normalized()
		var s := Vector3.UP.cross(f) * sx
		# foot cycle, driven by how this hip is really moving
		var hv := node_v[i]; hv.y = 0.0
		var sp := hv.length()
		var mdir := hv / sp if sp > unit * 0.5 else f
		var bound_ph: float = [0.0, 0.13, 0.52, 0.64][id]
		var trot_ph: float = [0.0, 0.5, 0.62, 0.12][id]
		var cyc := fposmod(ph / TAU + lerpf(trot_ph, bound_ph, lean), 1.0)
		var duty := lerpf(0.60, 0.42, lean)
		var amp := clampf(sp / (unit * 9.0), 0.0, 1.0)
		var travel: float
		var lift := 0.0
		if cyc < duty: travel = 1.0 - 2.0 * cyc / duty
		else:
			var k := (cyc - duty) / (1.0 - duty)
			travel = -cos(k * PI)
			lift = sin(k * PI)
		var stance := lerpf(p0.x - h0.x, 0.75, fat)
		var pitch_extra := 0.0
		var home := Vector3(hip.x, ground, hip.z) + s * stance * unit + f * unit * ((p0.z - h0.z) + (0.35 * fat if is_front else -0.15 * fat))
		var paw := home + mdir * travel * amp * ls * lerpf(0.95, 1.35, lean)
		paw.y = ground - global_position.y + 0.17 * ls * (1.0 + 0.2 * fat) + lift * amp * ls * lerpf(0.55, 0.75, lean) + hop
		if is_front and stand > 0.02:                     # paws dangle politely in front of the chest
			var hang := hip + f * unit * lerpf(0.75, 1.1, fat) + s * unit * 0.12 + Vector3.DOWN * unit * (1.15 + 0.06 * sin(time * 2.3 + id))
			paw = paw.lerp(hang, smoothstep(0.05, 0.6, stand)); pitch_extra = -1.1 * stand
		if stun > 0.0 or hop > unit * 0.6: paw += (s * 0.5 + f * (0.5 if is_front else -0.5)) * ls * 0.8
		var pitch := -lift * amp * 0.7 + (0.45 * amp * maxf(-travel - 0.4, 0.0) if cyc < duty else 0.0) * -1.0
		pitch += pitch_extra
		var splay := s * 0.35 * fat
		var toe := (f + splay).normalized()
		var pd := (toe * cos(pitch) + Vector3.UP * sin(pitch)).normalized()
		var pb := Basis(Vector3.UP.cross(pd).normalized(), Vector3.UP, pd)
		pb.y = pd.cross(pb.x)
		var ankle := paw + pb * (Vector3((a0.x - p0.x) * sx, a0.y - p0.y, a0.z - p0.z) * ls)
		# two-bone reach
		var l1 := (k0 - h0).length() * ls
		var l2 := (a0 - k0).length() * ls
		var v := ankle - hip
		var ln := clampf(v.length(), absf(l1 - l2) + 0.02 * ls, (l1 + l2) * 0.995)
		if v.length() > ln: hip = ankle - v.normalized() * ln
		v = v.normalized()
		var pole := (-f * 0.9 if is_front else f) + s * (0.25 + 0.8 * fat)
		pole = (pole - v * pole.dot(v)).normalized()
		var ca := clampf((l1 * l1 + ln * ln - l2 * l2) / (2.0 * l1 * ln), -1.0, 1.0)
		var knee := hip + v * l1 * ca + pole * l1 * sqrt(1.0 - ca * ca)
		var rp := Vector3(0.25 * sx, 0, -0.9 if is_front else 1.0)
		var mh := Vector3(h0.x * sx, h0.y, h0.z); var mk := Vector3(k0.x * sx, k0.y, k0.z)
		var ma := Vector3(a0.x * sx, a0.y, a0.z); var mp := Vector3(p0.x * sx, p0.y, p0.z)
		var th := 1.0 + 0.55 * fat
		_legs[id * 3] = _bone(mh, mk - mh, rp, hip, knee - hip, pole, ls, th)
		_legs[id * 3 + 1] = _bone(mk, ma - mk, rp, knee, ankle - knee, pole, ls, 1.0 + 0.45 * fat)
		var pm := pb.scaled_local(Vector3.ONE * ls * (1.0 + 0.2 * fat))
		_legs[id * 3 + 2] = Transform3D(pm, paw - pm * mp)

# --------------------------------------------------------------------------------------- face

func _step_face(dt: float) -> void:
	blink_in -= dt
	if blink_in <= 0.0:
		blink = 1.0
		blink_in = randf_range(1.6, 4.8) if randf() > 0.18 else 0.22
	blink = maxf(blink - dt * 7.5, 0.0)
	look_in -= dt
	if look_in <= 0.0:
		look_in = randf_range(0.6, 2.2)
		look_target = Vector2(randf_range(-0.28, 0.28), randf_range(-0.14, 0.16)) if randf() > 0.35 else Vector2.ZERO
	look = look.lerp(look_target, 1.0 - exp(-dt * 18.0))
	mood_happy = maxf(mood_happy - dt * 0.55, 0.0)
	mood_scared = maxf(mood_scared - dt * 1.6, 0.0)
	mood_angry = move_toward(mood_angry, 0.75 if sprint and speed > cruise() else 0.0, dt * 4.0)
	# reaching for food: open, stretch, SNAP
	var reach_yaw := clampf(yaw_rate * 0.07, -0.45, 0.45)
	var reach_pitch := -0.10
	var want_lunge := 0.0
	# bored? up he goes
	idle = idle + dt if speed < cruise() * 0.04 and steer.length() < 0.05 and stun <= 0.0 else 0.0
	var up := 1.0 if idle > 3.2 and fmod(idle - 3.2, 9.5) < 5.2 else 0.0
	stand_v += ((up - stand) * lerpf(70.0, 26.0, fat) - stand_v * lerpf(11.0, 6.0, fat)) * dt * (1.0 if idle > 0.0 else 3.5)
	stand = clampf(stand + stand_v * dt, 0.0, 1.25)
	glance = lerpf(glance, sin(idle * 1.15) * signf(sin(idle * 0.47)) * 0.75 if idle > 1.2 else 0.0, 1.0 - exp(-dt * 7.0))
	reach_yaw += glance
	reach_pitch += 0.12 * stand
	jaw_target = 0.0
	if snap_target != null and is_instance_valid(snap_target):
		var to := snap_target.global_position - head_pos()
		reach_yaw = clampf(wrapf(atan2(to.x, to.z) - yaw, -PI, PI), -1.25, 1.25)
		reach_pitch = clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.75, 0.4)
		var near := 1.0 - clampf((to.length() - unit * 1.6) / (unit * 3.5), 0.0, 1.0)
		want_lunge = 0.35 + 0.65 * near
		jaw_target = 0.45 + 0.55 * near
	var k := 1.0 - exp(-dt * (26.0 if snap_target else 11.0))
	head_yaw += (reach_yaw - head_yaw) * k
	head_pitch += (reach_pitch - head_pitch) * k
	lunge += (want_lunge - lunge) * (1.0 - exp(-dt * (30.0 if want_lunge > lunge else 9.0)))
	if chew > 0.0:
		chew -= dt
		jaw_target = maxf(jaw_target, 0.34 * maxf(0.0, sin(chew * 26.0)))
		head_roll = sin(chew * 13.0) * 0.07
	else: head_roll = lerpf(head_roll, 0.0, 1.0 - exp(-dt * 8.0))
	jaw += (jaw_target - jaw) * (1.0 - exp(-dt * (34.0 if jaw_target < jaw else 24.0)))
	# ears: springy, pinned back at speed, twitching when bored
	ear_twitch -= dt
	if ear_twitch <= 0.0:
		ear_twitch = randf_range(1.2, 4.5)
		ear_v[randi() % 2] += randf_range(7.0, 12.0)
	var back := clampf(speed / cruise(), 0.0, 1.6) * 0.28 + mood_angry * 0.25 + mood_scared * 0.5
	for e in 2:
		ear_v[e] += ((-back - ear[e]) * 320.0 - ear_v[e] * 15.0) * dt
		ear[e] += ear_v[e] * dt
	sniff = lerpf(sniff, (sin(time * 21.0) * maxf(0.0, sin(time * 1.3))) * (1.0 - clampf(speed / cruise(), 0.0, 0.7)), 0.5)

func munch(happy := 1.0) -> void:
	jaw = 0.75
	chew = 0.62
	mood_happy = clampf(mood_happy + happy, 0.0, 1.6)

# ------------------------------------------------------------------------------------- upload

func _upload() -> void:
	# roll boundaries -> a smoothly increasing "which roll am I in" value along the spine
	var total := 0.0
	for w in roll_w: total += w
	var depth := 0.205 * smoothstep(0.10, 0.72, fat)
	var local_fat := smoothstep(0.05, 0.75, fat)
	var edge := PackedFloat32Array([0.0])
	for w in roll_w: edge.append(edge[edge.size() - 1] + w / total)
	for i in NODES:
		var z := _rest_z[i]
		var s := 1.0 + (girth - 1.0) * _prof[i]
		if i < TAIL: s = 1.0 + 0.45 * fat + (girth - 1.0) * _prof[i]
		var t := (z - 0.15) / 8.5
		var ph := t * ROLLS
		var dm := 1.0
		if t > 0.0 and t < 1.0:
			var k := 0
			while k < ROLLS - 1 and t > edge[k + 1]: k += 1
			ph = k + (t - edge[k]) / (edge[k + 1] - edge[k])
			dm = roll_d[k]
		var g := 0.0
		if i >= TAIL:
			for gp in gulps:
				var d := (1.0 - gp.x) - (i - TAIL) / float(TRUNK)
				g += gp.y * exp(-d * d * 190.0) * (1.0 - smoothstep(0.35, 1.0, gp.x)) * lerpf(1.0, 0.42, fat)
		var kick := Vector3.ZERO
		if i >= TAIL:
			for wr in wrigglers:                                      # you can tell exactly how far down they've got
				var d := (1.0 - wr.x) - (i - TAIL) / float(TRUNK); var near := exp(-d * d * 150.0) * (1.0 - smoothstep(0.75, 1.0, wr.x)); var beat := wr.y * 21.0
				g += near * lerpf(0.55, 0.24, fat) * (0.8 + 0.35 * sin(beat)); kick += near * unit * girth * lerpf(0.30, 0.12, fat) * (quats[i] * Vector3(sin(beat * 0.83), 0.6 * sin(beat * 1.31), 0))
		var env := smoothstep(0.5, 2.1, z) * lerpf(1.0, 0.72, smoothstep(6.8, 8.4, z)) * (1.0 - smoothstep(8.5, 9.3, z))
		_p[i] = Vector4(pts[i].x, pts[i].y, pts[i].z, s)
		_q[i] = Vector4(quats[i].x, quats[i].y, quats[i].z, quats[i].w)
		var jw := smoothstep(-1.0, 0.6, z) * (1.0 - smoothstep(7.4, 8.8, z))
		var jj := jig[i] * jw + kick
		_j[i] = Vector4(jj.x, jj.y, jj.z, pulse[i] * jw + g)
		_r[i] = Vector4(ph, depth * env * dm, local_fat * _prof[i], ground - global_position.y)
		var a := maxi(i - 1, 0)
		var b := mini(i + 1, NODES - 1)
		var ds := maxf((pts[b] - pts[a]).length(), 1e-5)
		var kv := quats[i].inverse() * ((quats[b] * Vector3.BACK) - (quats[a] * Vector3.BACK)) / ds
		if i < TAIL + 3: kv *= 0.0            # the tail may bend as it likes without denting the rump
		_k[i] = Vector4(kv.x, kv.y, 0, 0)
	var hs := unit * (1.0 + 0.06 * fat)
	var hm := Transform3D(head_basis.scaled_local(Vector3.ONE * hs), pts[HEAD])
	head.transform = hm
	jaw_node.rotation.x = -(1.0 - jaw * 1.55) * 0.4189
	var happy := clampf(mood_happy, 0.0, 1.0)
	var open := lerpf(0.76, 0.68, fat) - mood_angry * 0.30 + mood_scared * 0.5 + happy * 0.06
	var shut := sin(clampf(blink, 0.0, 1.0) * PI)
	var top := lerpf(open, -0.62, shut)
	var bot := lerpf(-0.86 + fat * 0.12, -0.62, shut)
	for e in 2:
		var m := eye_mats[e]
		m.set_shader_parameter("lid_top", top)
		m.set_shader_parameter("lid_bottom", bot)
		m.set_shader_parameter("slant", mood_angry * 0.55 - mood_scared * 0.35 - 0.13 + happy * 0.16)
		m.set_shader_parameter("smile", happy * 0.55 * (1.0 - mood_angry))
		m.set_shader_parameter("look", look)
		m.set_shader_parameter("pupil", 0.62 + mood_scared * 0.2 + (0.12 if snap_target else 0.0))
	whisker_mat.set_shader_parameter("sway", Vector3(sin(time * 9.0) * 0.02 - yaw_rate * 0.02, sniff * 0.10 + sin(time * 5.0) * 0.015, -clampf(speed / cruise(), 0.0, 1.5) * 0.16))
	for m in [skin_mat, fur_mat]:
		m.set_shader_parameter("spine_p", _p)
		m.set_shader_parameter("spine_q", _q)
		m.set_shader_parameter("spine_j", _j)
		m.set_shader_parameter("spine_r", _r)
		m.set_shader_parameter("spine_k", _k)
		m.set_shader_parameter("head_m", hm)
		m.set_shader_parameter("leg_m", _legs)
		m.set_shader_parameter("ear_rot", ear)
		m.set_shader_parameter("ear_fold", Vector2(mood_scared, mood_scared) * 0.35)
		m.set_shader_parameter("jaw", jaw)
		m.set_shader_parameter("face_fat", smoothstep(0.04, 0.85, fat))
		m.set_shader_parameter("unit", unit)
		m.set_shader_parameter("strand_grow", fat * 0.75)
		m.set_shader_parameter("stretch", stretch)
		m.set_shader_parameter("face_expr", Vector4(mood_scared - mood_angry * 0.8 + happy * 0.5, 0.0, sniff, sniff))
