class_name Crowd
extends Node3D
## The neighbours. They stroll, they notice, they scream, they run. Swallowed whole, returned slightly used.

class Person:
	var kind := 0
	var at := Vector2.ZERO
	var y := 0.0
	var vy := 0.0
	var vel := Vector2.ZERO
	var yaw := 0.0
	var phase := 0.0
	var run := 0.0
	var panic := 0.0
	var outfit := 0
	var wet := false
	var fear := 0.0
	var down := 0.0               # sprawled on the floor for this long
	var roll := 0.0
	var roll_v := 0.0
	var think := 0.0
	var dir := 1.0
	var speed := 2.2
	var r := 0.78
	var jink := 0.0
	var safe := 0.0               # just been spat out: a sporting head start
	func pos3() -> Vector3: return Vector3(at.x, y, at.y)

const LOOKS := ["dad", "mum", "gran", "suit"]
const CRIES := ["AAAAAH!", "WEASEL!!", "RUN!", "NOPE NOPE NOPE", "IT'S HUGE!", "MY FENCE!", "MUMMY!", "CALL SOMEONE!"]
const WET_CRIES := ["NOT AGAIN!", "SO MUCH DROOL", "I SAW THINGS", "EWWWW!", "IT'S ROOMY IN THERE"]
const TARGET := 30

var game: Node
var city: City
var folk: Array[Person] = []
var views: Array[MultiMeshInstance3D] = []
var belly: Array[Person] = []       # currently inside the weasel
var hush := 0.0
var shout := 0.0
var mm_n := 48
var beat := 0

func setup(g: Node, c: City) -> void:
	game = g; city = c
	var parts: Dictionary = load("res://assets/city/street.res").get_meta("parts")
	for look: String in LOOKS + LOOKS.map(func(l: String) -> String: return l + "_far"):
		var k := look.get_slice("_", 0); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = parts[look]; mm.instance_count = mm_n; mm.visible_instance_count = 0
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/person.gdshader")
		m.set_shader_parameter("grey_hair", k == "gran"); m.set_shader_parameter("suit", k == "suit"); m.set_shader_parameter("cuff", 1.86 if k == "mum" else 1.48); m.set_shader_parameter("belt", 1.32 if k in ["dad", "suit"] else 0.0); m.set_shader_parameter("bare_legs", k in ["mum", "gran"])
		var v := MultiMeshInstance3D.new(); v.multimesh = mm; v.material_override = m; v.custom_aabb = AABB(Vector3(-2000, -10, -2000), Vector3(4000, 100, 4000)); add_child(v); views.append(v)
	for i in TARGET: _arrive(true)

func _arrive(first := false) -> void:
	var p := Person.new(); p.kind = randi() % 4; p.outfit = randi() % 40; p.phase = randf() * TAU; p.dir = 1.0 if randf() < 0.5 else -1.0; p.speed = randf_range(1.7, 2.8)
	var here: Vector2 = city.view_from if not first else Vector2(0, 46); var spread: float = 95.0 + game.cam_dist * 1.2
	for tries in 14:
		var k := int(round((here.y - City.STREET_Z) / City.PITCH)) + ([0, 0, 0, 0, 1, -1].pick_random() as int)
		p.at = Vector2(clampf(here.x + randf_range(-spread, spread), -318.0, 318.0), City.STREET_Z + k * City.PITCH + (8.0 if randf() < 0.5 else -8.0))
		if p.at.distance_to(here) > (18.0 if first else 40.0 + game.cam_dist * 0.7) and City.BOUNDS.has_point(p.at): break
	p.yaw = p.dir * PI * 0.5; p.at = city.push_out(p.at, 0.4); folk.append(p)

func scare(at: Vector2, reach: float) -> void:
	for p in folk:
		if p.at.distance_to(at) < reach: p.fear = maxf(p.fear, 3.0)

func launch(p: Person, v: Vector3) -> void:
	p.vel = Vector2(v.x, v.z); p.vy = v.y; p.y = maxf(p.y, 0.05); p.roll_v = randf_range(6, 11) * (1.0 if randf() < 0.5 else -1.0); p.fear = 5.0

func tick(dt: float, w: Weasel) -> void:
	hush -= dt; shout -= dt
	var h3 := w.head_pos(); var h := Vector2(h3.x, h3.z); var mid := w.chain[20]; var near := 5.0 + w.unit * 26.0; var threat := w.unit > 0.135; var top := clampf(w.cruise() * 0.74, 5.5, 10.5); var far: float = 150.0 + game.cam_dist * 1.9
	var i := folk.size() - 1; beat = (beat + 1) % 3; var step := dt; var close2 := pow(22.0 + game.cam_dist * 0.7, 2.0)
	while i >= 0:
		var p := folk[i]; i -= 1; dt = step
		if p.y <= 0.0 and p.at.distance_squared_to(h) > close2:            # far off, every third frame will do
			if i % 3 != beat: continue
			dt = step * 3.0
		p.safe -= dt; var d := p.at - h; var dist := minf(d.length(), (p.at - mid).length())
		if dist > far: folk.erase(p); continue
		if p.y > 0.0 or p.vy > 0.0:                       # airborne
			p.vy -= 38.0 * dt; p.y += p.vy * dt; p.at += p.vel * dt; p.roll += p.roll_v * dt; p.panic = 1.0; p.phase += dt * 22.0; p.run = 1.0
			if p.y <= 0.0:
				p.y = 0.0
				if p.vy < -9.0: p.vy *= -0.30; p.vel *= 0.6; Sfx.play_at("thud%d" % randi_range(1, 3), p.pos3(), -8.0, 1.7)
				else: p.vy = 0.0; p.down = 0.55; p.roll = PI * 0.5
			continue
		if p.down > 0.0:
			p.down -= dt; p.vel *= exp(-dt * 6.0); p.at += p.vel * dt; p.roll = lerpf(p.roll, 0.0 if p.down < 0.22 else PI * 0.5, 1.0 - exp(-dt * 14.0)); p.panic = 0.7
			if p.down <= 0.0: p.roll = 0.0; p.fear = 6.0; _cry(p, true)
			continue
		if threat and dist < near:
			if p.fear <= 0.0: _cry(p, false); for q in folk: if q.fear <= 0.0 and q.at.distance_to(p.at) < 9.0 and randf() < 0.6: q.fear = randf_range(1.5, 3.0)
			p.fear = maxf(p.fear, 2.6)
		p.fear -= dt
		var want: Vector2
		if p.fear > 0.0:
			p.jink -= dt
			if p.jink <= 0.0: p.jink = randf_range(0.5, 1.3); p.think = randf_range(-0.75, 0.75)
			var away := (p.at - (h if threat else mid)).normalized() if dist < near * 2.2 else Vector2.from_angle(-p.yaw + PI * 0.5)
			want = away.rotated(p.think) * top * (0.85 + 0.15 * p.speed / 2.8)
			p.panic = move_toward(p.panic, 1.0, dt * 6.0)
			if randf() < dt * 0.10: _cry(p, p.wet)
			if threat and dist < near * 0.7 and p.run > 0.7 and randf() < dt * 0.22: p.down = 0.9; p.vel *= 1.15; Sfx.play_at("thud%d" % randi_range(1, 3), p.pos3(), -12.0, 1.8)      # panic and shoelaces don't mix
		else:
			p.panic = move_toward(p.panic, 0.0, dt * 1.2); p.think -= dt
			if p.think <= 0.0: p.think = randf_range(3.0, 9.0); p.dir = -p.dir if randf() < 0.25 else p.dir; p.speed = 0.0 if randf() < 0.2 else randf_range(1.7, 2.8)
			var z := City.STREET_Z + roundf((p.at.y - City.STREET_Z) / City.PITCH) * City.PITCH; z += 8.0 if p.at.y > z else -8.0      # wander back to the pavement
			want = Vector2(p.dir * p.speed, clampf((z - p.at.y) * 0.8, -2.2, 2.2))
		p.vel = p.vel.lerp(want, 1.0 - exp(-dt * 7.0)); var before := p.at
		p.at = city.push_out(p.at + p.vel * dt, 0.42)
		if p.fear <= 0.0 and p.at.distance_to(before) < p.speed * dt * 0.3 and p.speed > 0.5: p.dir = -p.dir
		var sp := p.vel.length()
		if sp > 0.4: p.yaw = lerp_angle(p.yaw, atan2(p.vel.x, p.vel.y), 1.0 - exp(-dt * 11.0))
		p.run = lerpf(p.run, clampf(sp / 7.0, 0.0, 1.0) if sp > 3.2 else sp * 0.16, 1.0 - exp(-dt * 8.0)); p.phase += dt * (2.0 + sp * 1.9) if sp > 0.3 else 0.0
	if folk.size() < TARGET and randf() < step * 3.0: _arrive()
	_draw()

func _cry(p: Person, wet: bool) -> void:
	if hush <= 0.0: hush = randf_range(0.12, 0.45); Sfx.play_at("scream%d" % ([1, 3, 4, 2][p.kind]), p.pos3() + Vector3.UP * 3, -5.0, randf_range(0.9, 1.15))
	if shout <= 0.0 and p.at.distance_to(city.view_from) < 14.0 + game.cam_dist * 1.4: shout = 1.1; game.hud.floater((WET_CRIES if wet and p.wet else CRIES).pick_random(), p.pos3() + Vector3.UP * 3.9, Color("ffe27a"))

func _draw() -> void:
	var n := [0, 0, 0, 0, 0, 0, 0, 0]; var reach: float = 60.0 + game.cam_dist * 2.2; var up2: float = game.cam_dist * game.cam_dist
	for p in folk:
		var d2 := p.at.distance_squared_to(city.view_from); var k := p.kind + (4 if d2 + up2 > 1100.0 else 0)
		if d2 > reach * reach or n[k] >= mm_n: continue
		var b := Basis(Vector3.UP, p.yaw); var o := Vector3(p.at.x, p.y, p.at.y)
		if p.roll != 0.0: var c := Vector3(0, 1.6 if p.y > 0.0 else 0.35 * minf(absf(p.roll), 1.0), 0); b = b * Basis(Vector3.RIGHT, p.roll); o += c - b * Vector3(0, 1.6 if p.y > 0.0 else 0.0, 0)
		var mm := views[k].multimesh; mm.set_instance_transform(n[k], Transform3D(b, o)); mm.set_instance_custom_data(n[k], Color(fmod(p.phase, TAU), p.run, p.panic, p.outfit + (0.5 if p.wet else 0.0))); n[k] += 1
	for i in 8: views[i].multimesh.visible_instance_count = n[i]; views[i].visible = n[i] > 0
