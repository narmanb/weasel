class_name Food
extends Node3D
## Anything that ends up inside the weasel.

const KINDS := {
	"blueberry": {"r": 0.055, "y": 0.86, "crumb": Color(0.25, 0.28, 0.62), "name": "Blueberry"},
	"strawberry": {"r": 0.10, "y": 0.86, "crumb": Color(0.86, 0.10, 0.14), "name": "Strawberry"},
	"beetle": {"r": 0.10, "y": 0.42, "crumb": Color(0.12, 0.42, 0.34), "live": 0.32, "name": "Beetle"},
	"cheese": {"r": 0.16, "y": 0.44, "crumb": Color(0.97, 0.76, 0.28), "name": "Cheese"},
	"mouse": {"r": 0.17, "y": 0.44, "crumb": Color(0.80, 0.76, 0.70), "live": 0.62, "name": "Mouse"},
	"sausage": {"r": 0.19, "y": 0.31, "crumb": Color(0.60, 0.22, 0.10), "name": "Sausage"},
	"drumstick": {"r": 0.24, "y": 0.52, "crumb": Color(0.74, 0.42, 0.16), "name": "Drumstick"},
	"donut": {"r": 0.29, "y": 0.33, "crumb": Color(0.95, 0.50, 0.70), "name": "Donut"},
	"melon": {"r": 0.50, "y": 0.80, "crumb": Color(0.90, 0.25, 0.30), "name": "Watermelon"},
	"wheel": {"r": 0.62, "y": 0.42, "crumb": Color(0.97, 0.76, 0.28), "name": "Whole cheese"},
	"chicken": {"r": 0.60, "y": 0.62, "crumb": Color(0.72, 0.42, 0.16), "name": "Roast chicken"},
	"cake": {"r": 1.05, "y": 1.02, "crumb": Color(1.0, 0.80, 0.86), "name": "Wedding cake"},
}
var kind := ""
var r := 0.1
var speed := 0.0
var vel := Vector2.ZERO
var heading := 0.0
var think := 0.0
var clock := 0.0
var fear := 0.0
var eaten := 0.0
var grow := 0.0
var bump := 0.0
var home: Garden
var vis: Node3D
var cmat: ShaderMaterial
static var _coat: MultiMesh

static func make(k: String, sc: float, g: Garden) -> Food:
	var f := Food.new(); var d: Dictionary = KINDS[k]
	f.kind = k; f.r = d.r * sc; f.home = g; f.speed = d.get("live", 0.0)
	if k == "mouse":
		if _coat == null:
			_coat = MultiMesh.new(); _coat.transform_format = MultiMesh.TRANSFORM_3D; _coat.mesh = g.parts["mouse"]; _coat.instance_count = 7
			for i in 7: _coat.set_instance_transform(i, Transform3D())
		var m := MultiMeshInstance3D.new(); m.multimesh = _coat
		f.cmat = ShaderMaterial.new(); f.cmat.shader = load("res://shaders/critter.gdshader"); f.cmat.set_shader_parameter("strands", Weasel.strand_volume()); m.material_override = f.cmat; f.vis = m
	else:
		var m := MeshInstance3D.new(); m.mesh = g.parts[k]; m.material_override = g.prop_mat; f.vis = m
	f.add_child(f.vis); f.vis.position.y = d.y * f.r; f.vis.scale = Vector3.ONE * f.r
	f.heading = randf() * TAU; f.vis.rotation.y = f.heading; f.clock = randf() * 9.0
	return f

func pop_in() -> void: grow = 0.0
func center() -> Vector3: return global_position + Vector3.UP * r * 0.6

func tick(dt: float, w: Weasel) -> void:
	grow = minf(grow + dt * 3.0, 1.0)
	bump = maxf(bump - dt * 2.5, 0.0)
	var k := 1.0 + sin(grow * PI * 1.5) * 0.18 * (1.0 - grow) if grow < 1.0 else 1.0
	vis.scale = Vector3.ONE * r * smoothstep(0.0, 0.6, grow) * k * (1.0 + sin(bump * 18.0) * bump * 0.10)
	if speed <= 0.0: return
	clock += dt
	think -= dt
	var here := Vector2(global_position.x, global_position.z)
	var hp := w.head_pos(); var away := here - Vector2(hp.x, hp.z); var near := w.unit * 14.0 + 0.6
	var top := 0.0
	if away.length() < near:
		if fear <= 0.0 and kind == "mouse": Sfx.play_at("mouse%d" % randi_range(1, 2), global_position, -8.0)
		fear = 0.7
	fear = maxf(fear - dt, 0.0)
	if fear > 0.0:                                   # always slower than any weasel, so it is catchable
		heading = lerp_angle(heading, atan2(away.x, away.y) + sin(clock * 5.0) * 0.5, 1.0 - exp(-dt * 7.0)); top = Weasel.BASE_UNIT * 38.0 * speed * 0.72
	else:
		if think <= 0.0: think = randf_range(0.5, 2.2); vel.x = randf_range(-1.6, 1.6); vel.y = float(randf() > 0.4)
		heading += vel.x * dt; top = vel.y * speed * 0.9
	var town := here.length() > Garden.RADIUS + 1.0
	if not town and here.length() > Garden.RADIUS - 2.0: heading = lerp_angle(heading, atan2(-here.x, -here.y), 1.0 - exp(-dt * 6.0))
	for s in (home.solids if not town else []):
		var q := here - Vector2(s.node.position.x, s.node.position.z); var m: float = s.r + r
		if q.length() < m: here += q.normalized() * (m - q.length()); heading = lerp_angle(heading, atan2(q.x, q.y), 0.2)
	here += Vector2(sin(heading), cos(heading)) * top * dt
	global_position = Vector3(here.x, 0, here.y); vis.rotation.y = heading
	if cmat: cmat.set_shader_parameter("run", clampf(top / 1.0, 0.0, 1.0)); cmat.set_shader_parameter("clock", clock * (22.0 if fear > 0.0 else 12.0))
	elif top > 0.0: vis.rotation.z = sin(clock * 30.0) * 0.05
