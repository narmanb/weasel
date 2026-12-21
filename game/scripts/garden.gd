class_name Garden
extends Node3D
## The picnic: lawn, blanket, trees, rocks, sky and light.

const RADIUS := 27.0
var solids: Array[Dictionary] = []        # {node, r, kind, vel}
var blob_mats: Array[ShaderMaterial] = []
var sun: DirectionalLight3D
var env: Environment
var grass: Array[MultiMeshInstance3D] = []
var parts := {}
var prop_mat: ShaderMaterial
var scenery_mat: ShaderMaterial
var noise: Texture2D

func _init() -> void:
	parts = load("res://assets/props/props.res").get_meta("parts")
	noise = load("res://assets/textures/noise.png")
	prop_mat = ShaderMaterial.new(); prop_mat.shader = load("res://shaders/prop.gdshader")
	scenery_mat = ShaderMaterial.new(); scenery_mat.shader = load("res://shaders/scenery.gdshader")

func mat(path: String, blobs := false) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load(path); m.set_shader_parameter("noise", noise)
	if blobs: blob_mats.append(m)
	return m

func _ready() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 21
	_light(); _ground(); _grass(rng); _scenery(rng)

func _light() -> void:
	env = Environment.new()
	var sky := Sky.new(); sky.sky_material = mat("res://shaders/sky.gdshader"); sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.background_mode = Environment.BG_SKY; env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_energy = 0.80
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.tonemap_exposure = 1.0; env.tonemap_white = 3.5
	env.fog_enabled = true; env.fog_light_color = Color(0.93, 0.88, 0.74); env.fog_density = 0.0028; env.fog_sky_affect = 0.0; env.fog_sun_scatter = 0.15
	env.glow_enabled = true; env.glow_intensity = 0.45; env.glow_bloom = 0.03; env.glow_hdr_threshold = 1.05
	env.adjustment_enabled = true; env.adjustment_saturation = 1.08; env.adjustment_contrast = 1.03
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-47, 38, 0); sun.light_color = Color(1.0, 0.91, 0.75); sun.light_energy = 2.15
	sun.shadow_enabled = true; sun.shadow_blur = 1.3; sun.shadow_opacity = 0.88
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_blend_splits = false
	add_child(sun)

func _ground() -> void:
	var g := MeshInstance3D.new(); var p := PlaneMesh.new(); p.size = Vector2(400, 400); g.mesh = p
	g.material_override = mat("res://shaders/ground.gdshader", true); g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.position.y = -0.022; add_child(g)
	for b in [[Vector2(0, 0), Vector2(13, 9.6), 0.22, Color(0.70, 0.07, 0.07)], [Vector2(-12.5, 10.5), Vector2(8.5, 6.5), -0.5, Color(0.12, 0.32, 0.62)]]:
		var m := MeshInstance3D.new(); var q := PlaneMesh.new(); q.size = b[1]; q.subdivide_width = 40; q.subdivide_depth = 30; m.mesh = q
		var bm := mat("res://shaders/blanket.gdshader", true); bm.set_shader_parameter("size", b[1]); bm.set_shader_parameter("red", b[3]); m.material_override = bm
		m.position = Vector3(b[0].x, 0.004, b[0].y); m.rotation.y = b[2]; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m)
		blankets.append([b[0], b[1] * 0.5, b[2]])

var blankets := []
func on_blanket(p: Vector2, grow := 0.0) -> bool:
	for b in blankets:
		var l: Vector2 = (p - b[0]).rotated(b[2])
		if absf(l.x) < b[1].x + grow and absf(l.y) < b[1].y + grow: return true
	return false

func _tuft() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	var i := 0
	for b in 6:
		var a := rng.randf() * TAU; var off := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.05, 0.85)
		var f := Vector3(cos(a * 1.7), 0, sin(a * 1.7)); var s := f.cross(Vector3.UP); var h := rng.randf_range(0.6, 1.15); var w := rng.randf_range(0.060, 0.095)
		var lean := rng.randf_range(0.15, 0.55)
		for k in 2:
			var t := k * 0.52; var c := off + Vector3.UP * t * h + f * lean * t * t
			for e: float in [-1.0, 1.0]:
				st.set_normal((f + s * e * 0.6).normalized()); st.set_uv(Vector2(e, t)); st.add_vertex(c + s * e * w * (1.0 - t * 0.6))
		st.set_normal(f); st.set_uv(Vector2(0, 1.0)); st.add_vertex(off + Vector3.UP * h + f * lean)
		for q in [0, 1, 2, 2, 1, 3, 2, 3, 4]: st.add_index(i + q)
		i += 5
	return st.commit()

func _grass(rng: RandomNumberGenerator) -> void:
	var mesh := _tuft(); var m := mat("res://shaders/grass.gdshader", true)
	const C := 7.0
	for cx in range(-5, 5):
		for cz in range(-5, 5):
			var o := Vector2(cx, cz) * C; var mid := o + Vector2.ONE * C * 0.5
			if mid.length() > 35.0: continue
			var xf: Array[Transform3D] = []
			for i in 480:
				var p := o + Vector2(rng.randf(), rng.randf()) * C
				if on_blanket(p, 0.02): continue
				var out := smoothstep(16.0, 30.0, p.length())
				var h := lerpf(0.105, 0.42, out) * rng.randf_range(0.7, 1.25)
				var w := lerpf(0.11, 0.26, out)
				xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(w, h, w)), Vector3(p.x, 0, p.y)))
			if xf.is_empty(): continue
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = xf.size()
			for i in xf.size(): mm.set_instance_transform(i, xf[i])
			var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = m; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 38.0; mi.visibility_range_end_margin = 4.0
			add_child(mi); grass.append(mi)

func set_grass_density(k: float) -> void:
	for g in grass: g.multimesh.visible_instance_count = int(g.multimesh.instance_count * k)

func prop(kind: String, at: Vector3, sc: float, rot := 0.0, m: Material = null) -> MeshInstance3D:
	var i := MeshInstance3D.new(); i.mesh = parts[kind]; i.material_override = m if m else prop_mat
	i.transform = Transform3D(Basis(Vector3.UP, rot).scaled(Vector3.ONE * sc), at); add_child(i); return i

func _tree(p: Vector2, s: float, rng: RandomNumberGenerator, solid := true) -> void:
	var rot := rng.randf() * TAU
	var far := "" if solid else "_far"
	var t := prop("trunk" + far, Vector3(p.x, 0, p.y), s, rot, scenery_mat if solid else null)
	var lm := mat("res://shaders/leaves.gdshader")
	var hue := rng.randf()
	lm.set_shader_parameter("light_", Color(0.42, 0.56, 0.14).lerp(Color(0.66, 0.62, 0.18), hue * 0.7)); lm.set_shader_parameter("dark", Color(0.09, 0.19, 0.05).lerp(Color(0.16, 0.20, 0.05), hue))
	var c := MeshInstance3D.new(); c.mesh = parts["crown" + far]; c.material_override = lm; t.add_child(c)
	if not solid: c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if solid: solids.append({"node": t, "r": 0.46 * s, "kind": "tree", "leaves": lm, "shake": 0.0, "vel": Vector2.ZERO, "h": 9.0})

func _scenery(rng: RandomNumberGenerator) -> void:
	for p in [Vector2(-9.5, -9.0), Vector2(15.5, 9.0), Vector2(13.0, -13.0)]: _tree(p, rng.randf_range(1.7, 2.1), rng)
	for i in 44:                                       # woodland edge
		var a := i / 44.0 * TAU + rng.randf_range(-0.05, 0.05)
		_tree(Vector2.from_angle(a) * rng.randf_range(31.0, 44.0), rng.randf_range(2.1, 3.6), rng, false)
	for i in 56:
		var a := i / 56.0 * TAU + rng.randf_range(-0.04, 0.04); var lm := mat("res://shaders/leaves.gdshader")
		lm.set_shader_parameter("light_", Color(0.36, 0.50, 0.15).lerp(Color(0.52, 0.56, 0.20), rng.randf()))
		var q := Vector2.from_angle(a) * rng.randf_range(28.4, 31.0)
		prop("bush", Vector3(q.x, -0.1, q.y), rng.randf_range(1.6, 3.1), rng.randf() * TAU, lm)
	for d in [["rock_a", 7.8, 6.2, 0.62], ["rock_b", 8.7, 5.4, 0.36], ["rock_b", -7.5, 3.4, 0.75], ["rock_a", 3.5, -8.4, 1.05], ["rock_b", 4.9, -7.9, 0.45], ["rock_a", -17.0, -3.5, 1.7], ["rock_b", 19.0, -1.5, 1.35], ["rock_a", -4.0, 18.5, 1.25], ["rock_b", 8.0, 19.5, 0.9]]:
		var r := prop(d[0], Vector3(d[1], d[3] * 0.38, d[2]), d[3], rng.randf() * TAU, scenery_mat)
		solids.append({"node": r, "r": 0.88 * d[3], "kind": "rock", "vel": Vector2.ZERO, "h": d[3]})
	for d in [[-6.0, -4.9, 0.55], [10.5, -4.5, 0.8], [-14.5, -13.0, 1.0]]:
		var r := prop("stump", Vector3(d[0], d[2] * 0.80, d[1]), d[2], rng.randf() * TAU, scenery_mat)
		solids.append({"node": r, "r": 0.86 * d[2], "kind": "stump", "vel": Vector2.ZERO, "h": d[2]})

func _process(dt: float) -> void:
	for s in solids:
		if s.has("leaves") and s.shake > 0.0:
			s.shake = maxf(s.shake - dt * 1.6, 0.0); s.leaves.set_shader_parameter("shake", s.shake)
		if s.vel.length_squared() > 0.0001:           # kicked out of the way by a very large weasel
			var n: Node3D = s.node; var v: Vector2 = s.vel
			n.position += Vector3(v.x, 0, v.y) * dt
			var ax := Vector3(v.y, 0, -v.x).normalized(); n.rotate(ax, v.length() * dt / maxf(s.r, 0.1) * 0.6)
			s.vel = v * exp(-dt * 2.6)
			var q := Vector2(n.position.x, n.position.z)
			if q.length() > RADIUS - 0.5: s.vel = -q.normalized() * v.length() * 0.5
