extends Node3D
## The picnic, the street beyond it, and the weasel who eats both.

const COMPARE := [[0.45, "a guinea pig"], [1.0, "a pineapple"], [2.2, "a chihuahua"], [4.5, "a house cat"], [7.0, "a bowling ball"], [12.0, "a car tyre"], [25.0, "a sack of cement"], [40.0, "a labrador"], [70.0, "a washing machine"], [110.0, "a giant panda"], [180.0, "a gorilla"], [300.0, "a grand piano"], [420.0, "a grizzly bear"], [700.0, "a dairy cow"], [1300.0, "a small car"], [2600.0, "a hippo"], [5500.0, "an elephant"], [12000.0, "a double-decker bus"], [40000.0, "a humpback whale"], [150000.0, "a blue whale"], [420000.0, "the space station"], [1e7, "the Eiffel Tower"], [5.9e9, "the Great Pyramid"], [7.3e22, "THE MOON"]]
const QUALITY := [{"n": "Ultra", "shells": 24, "grass": 1.0, "scale": 1.0, "msaa": 2}, {"n": "High", "shells": 17, "grass": 0.8, "scale": 1.0, "msaa": 2}, {"n": "Medium", "shells": 12, "grass": 0.55, "scale": 0.85, "msaa": 2}, {"n": "Low", "shells": 8, "grass": 0.32, "scale": 0.7, "msaa": 1}]
const FOODS := 46
const MAX_SIZE := 2.9            # as much weasel as this street can hold

var garden: Garden
var rampage: Rampage
var weasel: Weasel
var hud: Hud
var cam: Camera3D
var foods: Array[Food] = []
var cam_yaw := PI
var cam_pitch := 0.62
var cam_pos := Vector3.ZERO
var cam_focus := Vector3.ZERO
var cam_dist := 5.0
var cam_hold := 0.0
var shake := 0.0
var trauma := Vector3.ZERO
var autopilot := false
var quality := 1
var auto_quality := true
var slow_for := 0.0
var warm := 0.0
var compare_i := 0
var bite_wait := 0.0
var refill := 0.0
var locked := false
var self_wait := 0.0
var too_big_wait := 0.0
var wall_wait := 0.0
var label_wait := 0.0
var edge_wait := 0.0
var show_off := 0.0             # counts down while something enormous is falling over
var show_at := Vector3.ZERO
var pilot_wait := 0.0
var pilot_goal := Vector2.INF
var pilot_lost := 0.0
var pilot_turn := 0.0
var steps := 0
var crumbs: Array[CPUParticles3D] = []
var puffs: Array[CPUParticles3D] = []
var stars: CPUParticles3D
var ci := 0
var pi_ := 0

func _ready() -> void:
	randomize()
	add_child(Sfx.new())
	garden = Garden.new(); add_child(garden)
	weasel = Weasel.new(); add_child(weasel)
	cam = Camera3D.new(); cam.fov = 42.0; add_child(cam); cam.make_current()
	hud = Hud.new(); hud.game = self
	var layer := CanvasLayer.new(); add_child(layer); layer.add_child(hud)
	_make_particles()
	rampage = Rampage.new(); add_child(rampage); rampage.setup(self)
	weasel.stepped.connect(_on_step)
	weasel.gulped.connect(func() -> void: Sfx.any("gulp", 2, -5.0, lerpf(1.25, 0.65, weasel.fat)))
	weasel.place(Vector2(0, -1.0), 0.4)
	rampage.start()
	for i in FOODS: _spawn(true)
	set_quality(1 if OS.has_feature("mobile") else 0)
	cam_focus = weasel.node_pos(40); _camera(1.0)

func set_quality(q: int) -> void:
	quality = clampi(q, 0, QUALITY.size() - 1)
	var s: Dictionary = QUALITY[quality]
	weasel.set_shells(s.shells); garden.set_grass_density(s.grass)
	get_viewport().scaling_3d_scale = s.scale; get_viewport().msaa_3d = s.msaa

# ------------------------------------------------------------------------------------- food

func _spawn(anywhere := false, forced := "", where := Vector2.INF) -> Food:
	var kinds := Food.KINDS.keys()
	var pick := forced
	var sc := 1.0
	for tries in 60:
		if pick != "" : break
		var k: String = kinds.pick_random(); var r: float = Food.KINDS[k].r
		sc = randf_range(0.9, 1.25) * minf(pow(maxf(weasel.unit / 0.35, 1.0), 0.9), 1.6)
		var rel := r * sc / weasel.unit
		if rel > 0.45 and rel < 3.6 and (rel < 2.5 or randf() < 0.22): pick = k
	if pick == "": pick = "cake" if weasel.size > 0.9 else "mouse"
	var f := Food.make(pick, sc, garden)
	var at := where
	var w2 := weasel.chain[Weasel.TRUNK]; var town := w2.length() > Garden.RADIUS + 1.0
	if at == Vector2.INF:
		for tries in 24:
			if town: at = w2 + Vector2.from_angle(randf() * TAU) * randf_range(8.0, 34.0 + weasel.unit * 25.0)
			else:
				at = Vector2.from_angle(randf() * TAU) * sqrt(randf()) * (Garden.RADIUS - 2.5)
				if randf() < 0.45: at *= 0.45
			var ok := at.distance_to(w2) > weasel.body_length() * 0.7 + f.r and (not town or rampage.city.push_out(at, f.r + 0.2).distance_to(at) < 0.01)
			if at.length() < Garden.RADIUS + 1.0:
				for s in garden.solids:
					if at.distance_to(Vector2(s.node.position.x, s.node.position.z)) < s.r + f.r + 0.15: ok = false
			for o in foods:
				if at.distance_to(Vector2(o.position.x, o.position.z)) < o.r + f.r: ok = false
			if not anywhere and cam.is_position_in_frustum(Vector3(at.x, 0, at.y)) and at.distance_to(w2) < cam_dist * 1.6 and tries < 16: ok = false
			if ok: break
	add_child(f); f.global_position = Vector3(at.x, 0, at.y)
	if anywhere: f.grow = 1.0
	foods.append(f)
	return f

## Picnic food matters less and less: past a certain size, the street is the menu.
func food_target() -> int: return int(lerpf(FOODS, 0.0, smoothstep(0.95, 1.6, weasel.size)))

func _recycle() -> void:            # left behind on the other side of a hedge? it turns up nearer to him
	for f: Food in foods:
		var d := Vector2(f.position.x, f.position.z).distance_to(weasel.chain[Weasel.TRUNK])
		if d > 46.0 + weasel.unit * 30.0 or f.r < weasel.unit * 0.12: foods.erase(f); f.queue_free(); return

func edible(f: Food) -> bool: return f.r < weasel.unit * 2.75

func gain(rel_gain: float) -> void:
	var g := 0.0056 * rel_gain / (1.0 + maxf(weasel.size - 1.0, 0.0) * 0.4 + smoothstep(1.22, 1.42, weasel.size) * 2.7)      # walls are filling
	var before := weasel.tier()
	if weasel.size < MAX_SIZE and weasel.size + g >= MAX_SIZE: hud.toast("STREET FULL"); hud.note("Of weasel.")
	weasel.set_size(minf(weasel.size + g, MAX_SIZE))
	if weasel.tier() > before: _tier_up()
	while compare_i < COMPARE.size() and weasel.mass >= COMPARE[compare_i][0]:
		compare_i += 1
		if compare_i > 1: hud.note("As heavy as " + COMPARE[compare_i - 1][1] + "!")

## Down it goes. rel = how big a mouthful for his size, worth = how fattening.
func gulp(rel: float, what: String, crumb: Color, worth := 1.0, quiet := false) -> void:
	gain(pow(rel, 1.15) * worth)
	var m := weasel.mouth_pos()
	weasel.health = minf(weasel.health + 0.03, 1.0)
	if quiet: return                                               # one of a dozen at once
	weasel.munch(0.35 + rel * 0.3)
	weasel.swallow(0.14 + rel * 0.13)
	_burst(m, crumb, rel)
	if rel > 0.25 and what != "" and (label_wait <= 0.0 or worth > 1.1): label_wait = 0.45 * weasel.fat; hud.floater(what, m + Vector3.UP * weasel.unit * 1.6, crumb)
	Sfx.any("munch", 4, -4.0, lerpf(1.25, 0.72, weasel.fat))
	if rel > 1.9 or randf() < 0.035 * (1.0 + weasel.fat): get_tree().create_timer(0.75).timeout.connect(_burp)
	buzz(18)
	shake = maxf(shake, 0.05 + rel * 0.05)

func gulp_wall(rel_gain: float, what: String, crumb: Color) -> void:
	gain(rel_gain); weasel.health = minf(weasel.health + 0.04, 1.0)
	_burst(weasel.mouth_pos(), crumb, 2.0); Sfx.any("munch", 4, -7.0, lerpf(1.0, 0.6, weasel.fat))
	if wall_wait <= 0.0: wall_wait = 0.9; var say: String = ["Chunk of %s", "More %s", "%s, medium rare", "Crunchy %s"].pick_random() % what.to_lower(); hud.floater(say[0].to_upper() + say.substr(1), weasel.mouth_pos() + Vector3.UP * weasel.unit * 1.6, crumb)
	if randf() < 0.05: get_tree().create_timer(0.75).timeout.connect(_burp)

func _eat(f: Food) -> void:
	foods.erase(f)
	var rel := f.r / weasel.unit; var d: Dictionary = Food.KINDS[f.kind]
	gulp(rel, d.name, d.crumb)
	if f.kind == "mouse" or randf() < 0.14: _voice("dook", 4, -7.0)
	var tw := create_tween()                                   # sucked into the mouth
	tw.tween_method(func(t: float) -> void:
		if is_instance_valid(f): f.global_position = f.global_position.lerp(weasel.mouth_pos() - Vector3.UP * f.r * 0.5, t); f.vis.scale = Vector3.ONE * f.r * (1.0 - t * 0.92), 0.0, 1.0, 0.11)
	tw.tween_callback(f.queue_free)

func _tier_up() -> void:
	hud.toast(Weasel.TIERS[weasel.tier()].to_upper() + "!")
	Sfx.play("tierup", -3.0, lerpf(1.15, 0.8, weasel.fat))
	Sfx.play("wobble", -8.0, lerpf(1.2, 0.7, weasel.fat))
	for i in range(Weasel.TAIL, Weasel.HEAD): weasel.pulse_v[i] += 1.5 * sin((i - Weasel.TAIL) * 0.35)
	stars.global_position = weasel.node_pos(34) + Vector3.UP * weasel.radius(); stars.scale_amount_min = weasel.unit * 0.5; stars.scale_amount_max = weasel.unit * 1.3
	stars.initial_velocity_min = weasel.unit * 18.0; stars.initial_velocity_max = weasel.unit * 42.0; stars.gravity = Vector3.DOWN * weasel.unit * 60.0; stars.restart()
	shake = 0.4; buzz(60)
	var tip: String = {3: "The gate's open. Just saying.", 6: "Those houses look crumbly...", 9: "What about that tower?"}.get(weasel.tier(), "")
	if tip != "": get_tree().create_timer(2.2).timeout.connect(func() -> void: hud.note(tip))

func set_size_test(s: float) -> void:
	weasel.set_size(minf(s, MAX_SIZE)); weasel.shift_rolls(1.0)
	compare_i = 0
	while compare_i < COMPARE.size() and weasel.mass >= COMPARE[compare_i][0]: compare_i += 1
	for f: Food in foods.duplicate():
		var rel := f.r / weasel.unit
		if f.speed <= 0.0 and (rel < 0.35 or rel > 5.0): foods.erase(f); f.queue_free()
	while foods.size() < food_target(): _spawn(true)
	hud.toast(Weasel.TIERS[weasel.tier()].to_upper()); _burp()

## Test tools: straight to the good bits.
func jump_to(at: Vector2, dir: float) -> void:
	weasel.place(at, dir); cam_yaw = dir + PI; cam_focus = weasel.node_pos(40); cam_dist = weasel.unit * 40.0; rampage.city.view_from = at; rampage.city.promote_wait = 0.0
	for b in rampage.city.order: rampage.city._pack(b)

func _voice(n: String, c: int, db: float) -> void: Sfx.any(n, c, db, lerpf(1.35, 0.52, smoothstep(0.0, 1.1, weasel.size)))
func _burp() -> void:
	var s := weasel.fat
	Sfx.play("burp%d" % (1 if s < 0.3 else (2 if s < 0.7 else 3)), lerpf(-10.0, -2.0, s), lerpf(1.7, 0.72, s))
	weasel.jaw = 0.9; weasel.chew = 0.0; weasel.mood_happy = 1.2
	for i in range(Weasel.TAIL + 10, Weasel.HEAD): weasel.pulse_v[i] -= 0.8 * (0.3 + s)
	_puff(weasel.mouth_pos(), 3, weasel.unit * 1.3, Color(0.86, 0.95, 0.72, 0.35))
	rampage.burped()

func buzz(ms: int) -> void:
	if OS.has_feature("mobile"): Input.vibrate_handheld(ms, 0.4)
	for p in pads(): Input.start_joy_vibration(p, 0.25, 0.15, ms / 1000.0)

# ----------------------------------------------------------------------------------- effects

func _make_particles() -> void:
	var chunk := SphereMesh.new(); chunk.radius = 0.5; chunk.height = 0.8; chunk.radial_segments = 7; chunk.rings = 4
	var cm := StandardMaterial3D.new(); cm.vertex_color_use_as_albedo = true; cm.vertex_color_is_srgb = true; cm.roughness = 0.75; chunk.material = cm
	var quad := QuadMesh.new(); quad.size = Vector2.ONE; var pm := garden.mat("res://shaders/puff.gdshader"); pm.set_shader_parameter("tint", Color.WHITE); quad.material = pm
	var shrink := Curve.new(); shrink.add_point(Vector2(0, 1)); shrink.add_point(Vector2(0.6, 0.85)); shrink.add_point(Vector2(1, 0))
	var swell := Curve.new(); swell.add_point(Vector2(0, 0.35)); swell.add_point(Vector2(0.3, 0.85)); swell.add_point(Vector2(1, 1.25))
	var fade := Gradient.new(); fade.set_color(0, Color(1, 1, 1, 0.9)); fade.set_color(1, Color(1, 1, 1, 0))
	for i in 6:
		var c := CPUParticles3D.new(); c.mesh = chunk; c.one_shot = true; c.emitting = false; c.explosiveness = 0.95; c.lifetime = 0.75; c.amount = 18; c.direction = Vector3.UP; c.spread = 75.0; c.scale_amount_curve = shrink
		c.angular_velocity_max = 700.0; c.particle_flag_rotate_y = true; c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(c); crumbs.append(c)
	for i in 10:
		var c := CPUParticles3D.new(); c.mesh = quad; c.one_shot = true; c.emitting = false; c.explosiveness = 0.95; c.lifetime = 0.7; c.amount = 7; c.direction = Vector3.UP; c.spread = 85.0; c.scale_amount_curve = swell; c.color_ramp = fade
		c.damping_min = 3.0; c.damping_max = 6.0; c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(c); puffs.append(c)
	var slip := BoxMesh.new(); slip.size = Vector3(1.0, 0.05, 0.62); var st := SurfaceTool.new()             # confetti, held at a slant so it flickers as it spins
	st.append_from(slip, 0, Transform3D(Basis.from_euler(Vector3(0.9, 0.0, 0.35)), Vector3.ZERO)); var paper := st.commit(); paper.surface_set_material(0, cm)
	stars = CPUParticles3D.new(); stars.mesh = paper; stars.angular_velocity_min = -900.0; stars.angular_velocity_max = 900.0; stars.angle_max = 360.0; stars.particle_flag_rotate_y = true; stars.one_shot = true; stars.emitting = false; stars.explosiveness = 0.98; stars.lifetime = 1.3; stars.amount = 60; stars.direction = Vector3.UP; stars.spread = 65.0; stars.scale_amount_curve = shrink
	var g := Gradient.new(); g.offsets = PackedFloat32Array([0, 0.25, 0.5, 0.75, 1]); g.colors = PackedColorArray([Color("ffd34d"), Color("ff6f91"), Color("7ce0c3"), Color("fff3c4"), Color("ff9f45")]); g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	stars.color_initial_ramp = g; add_child(stars)

func _burst(at: Vector3, col: Color, rel: float) -> void:
	var c := crumbs[ci]; ci = (ci + 1) % crumbs.size(); var u := weasel.unit
	c.global_position = at; c.color = col; c.scale_amount_min = u * 0.08 * (0.7 + rel * 0.4); c.scale_amount_max = u * 0.26 * (0.7 + rel * 0.4)
	c.initial_velocity_min = u * 7.0; c.initial_velocity_max = u * 20.0; c.gravity = Vector3.DOWN * u * 85.0; c.restart()

func _puff(at: Vector3, n: int, s: float, col := Color(0.86, 0.78, 0.60, 0.45)) -> void:
	var c := puffs[pi_]; pi_ = (pi_ + 1) % puffs.size()
	c.global_position = at; c.amount = n; c.color = col; c.scale_amount_min = s * 0.7; c.scale_amount_max = s * 1.4; c.initial_velocity_min = s * 0.8; c.initial_velocity_max = s * 3.2; c.gravity = Vector3.UP * s * 0.8; c.restart()

func _on_step(p: float) -> void:
	steps += 1
	if p < 0.25:
		if weasel.speed > 0.5: Sfx.any("step", 3, -20.0, 1.2)
		return
	Sfx.any("thud", 3, lerpf(-26.0, -11.0, p), lerpf(1.5, 0.75, weasel.fat))
	if weasel.speed > weasel.cruise() * 0.5:
		var i := Weasel.TAIL + (5 if steps % 2 == 0 else 28)
		var at := weasel.node_pos(i); at.y = 0.06
		if not garden.on_blanket(Vector2(at.x, at.z)): _puff(at, 5, weasel.radius() * 1.1 * p, Color(0.80, 0.72, 0.52, 0.30))
	if hud.footstep_rumble: buzz(int(8 + 14 * p))
	shake = maxf(shake, 0.05 * p)

# ---------------------------------------------------------------------------------- the frame

func _process(dt: float) -> void:
	dt = minf(dt, 0.06)
	_input_frame(dt)
	weasel.advance(dt)
	_collide(dt)
	rampage.walls(dt); rampage.bumps(dt)
	_hunt(dt)
	rampage.gnaw(dt)
	for f in foods: f.tick(dt, weasel)
	refill += dt; wall_wait -= dt; label_wait -= dt
	if refill > 0.35:
		refill = 0.0; _recycle()
		if foods.size() < food_target(): _spawn()
	_camera(dt)
	rampage.tick(dt)
	_blobs()
	_watch_fps(dt)

## Its own function so tools/test_input.gd can plug in a pretend controller.
func pads() -> Array[int]: return Input.get_connected_joypads()

func _input_frame(dt: float) -> void:
	var s := hud.stick
	var look := hud.take_look()
	var run := hud.sprinting
	for p in pads():
		var j := Vector2(Input.get_joy_axis(p, JOY_AXIS_LEFT_X), Input.get_joy_axis(p, JOY_AXIS_LEFT_Y))
		if j.length() > 0.18: s = j * ((j.length() - 0.18) / 0.82 / j.length()); hud.pad_used = true
		var d := Vector2(int(Input.is_joy_button_pressed(p, JOY_BUTTON_DPAD_RIGHT)) - int(Input.is_joy_button_pressed(p, JOY_BUTTON_DPAD_LEFT)), int(Input.is_joy_button_pressed(p, JOY_BUTTON_DPAD_DOWN)) - int(Input.is_joy_button_pressed(p, JOY_BUTTON_DPAD_UP)))
		if d != Vector2.ZERO: s = d.normalized(); hud.pad_used = true
		var r := Vector2(Input.get_joy_axis(p, JOY_AXIS_RIGHT_X), Input.get_joy_axis(p, JOY_AXIS_RIGHT_Y))
		if r.length() > 0.2: look += r * dt * Vector2(2.6, 1.5)
		if Input.get_joy_axis(p, JOY_AXIS_TRIGGER_RIGHT) > 0.35 or Input.is_joy_button_pressed(p, JOY_BUTTON_A) or Input.is_joy_button_pressed(p, JOY_BUTTON_RIGHT_SHOULDER): run = true
	var k := Vector2(int(Input.is_key_pressed(KEY_D)) - int(Input.is_key_pressed(KEY_A)), int(Input.is_key_pressed(KEY_S)) - int(Input.is_key_pressed(KEY_W)))
	if k != Vector2.ZERO: s = k.normalized()
	if Input.is_key_pressed(KEY_SHIFT): run = true
	if look != Vector2.ZERO:
		cam_yaw -= look.x; cam_pitch = clampf(cam_pitch + look.y, 0.12, 1.25); cam_hold = 1.4
	var fwd := Vector2(-sin(cam_yaw), -cos(cam_yaw)); var right := Vector2(-fwd.y, fwd.x)
	weasel.steer = (right * s.x - fwd * s.y).limit_length(1.0)
	weasel.sprint = run and weasel.steer.length() > 0.1
	if autopilot: _autopilot(dt)
	if not locked and weasel.steer.length() > 0.3: lock_rotation(get_viewport().get_visible_rect().size.x < get_viewport().get_visible_rect().size.y)

func lock_rotation(portrait: bool) -> void:           # never spins round mid-game: whichever way he set off, it stays
	locked = true
	if OS.has_feature("mobile"): DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_PORTRAIT if portrait else DisplayServer.SCREEN_SENSOR_LANDSCAPE)

func _autopilot(dt: float) -> void:
	var h := weasel.chain[Weasel.TRUNK]; var u := weasel.unit; var city := rampage.city
	pilot_wait -= dt
	var pick := [Vector2.INF, 1e9]
	var rate := func(at: Vector2, r: float, bonus := 0.0) -> void:
		if not City.BOUNDS.grow(-u * 3.0).has_point(at): return
		var to := at - h; var c := to.length() + absf(weasel.forward().angle_to(to)) * u * 7.0 - r * 2.0 - bonus
		if c < pick[1]: pick[1] = c; pick[0] = at
	for f in foods:
		if edible(f): rate.call(Vector2(f.position.x, f.position.z), f.r)
	for t in city.around(h, 14.0 + u * 26.0):
		if rampage.edible(t.r) and t.kind != "tower" and t.r > u * 0.3: rate.call(t.at, t.r)
	if rampage.edible(0.78) and u < 3.0:
		for p in rampage.crowd.folk: rate.call(p.at, 0.8, u * 3.0)
	for b in city.near_houses:
		if b.state == Building.STAND and u > b.tough * 1.02: rate.call(b.some_wall(h), 2.0, u * 12.0)
	var best: Vector2 = pick[0]
	if best == Vector2.INF: best = Vector2(0, 46) if h.y < 30.0 and absf(h.x) < 27.0 else (Vector2(150, 80) if u > 1.9 else Vector2(clampf(h.x + 60.0, -200, 200), 46))
	weasel.steer = (best - h).normalized()
	if pilot_wait <= -1.2:                                              # not getting anywhere? try another way round
		if h.distance_to(pilot_goal) < u * 7.0: pilot_lost = randf_range(0.7, 1.5); pilot_turn = randf_range(1.3, 2.6) * (1.0 if randf() < 0.5 else -1.0)
		pilot_goal = h; pilot_wait = 0.0
	if pilot_lost > 0.0: pilot_lost -= dt; weasel.steer = weasel.steer.rotated(pilot_turn); return
	for s in garden.solids:
		var q := h - Vector2(s.node.position.x, s.node.position.z); var m: float = s.r + u * 5.0
		if q.length() < m and s.r > u * 1.5: weasel.steer = (weasel.steer + q.normalized() * (1.0 - q.length() / m) * 2.5 + q.normalized().orthogonal() * 0.5).normalized()
	if u < 0.9:                                                       # mind the walls and fences until they're lunch
		var look := h + weasel.steer * u * 9.0
		for t in city.around(look, u * 3.0):
			if rampage.edible(t.r) or t.loose or City.KINDS[t.kind].has("house"): continue
			var q := h - t.nearest(h); weasel.steer = (weasel.steer + q.normalized() * 0.9 + q.normalized().orthogonal() * signf(q.normalized().orthogonal().dot(weasel.steer) + 0.01) * 0.9).normalized()

func _hunt(dt: float) -> void:
	bite_wait -= dt; too_big_wait -= dt
	var w := weasel
	var m := w.head_pos() + w.head_basis.z * w.unit * 0.6
	var fwd := w.forward()
	var best: Food = null; var bd := 1e9
	for f in foods:
		var c := f.center(); var to := c - m; to.y *= 0.4; var d := to.length() - f.r * 0.7
		if not edible(f):
			if d < w.unit * 0.9: _nudge(f, Vector2(to.x, to.z).normalized(), w.unit * 0.9 - d)
			continue
		if d > w.unit * 4.6: continue
		if d > w.unit * 1.2 and absf(fwd.angle_to(Vector2(to.x, to.z))) > 1.35: continue
		if d < bd: bd = d; best = f
	var other := rampage.scan(m, fwd)                        # cars, bins, neighbours
	if other[0] != null and other[1] < bd:
		w.snap_target = rampage.aim
		if bite_wait <= 0.0 and other[1] < w.unit * 1.25 and (w.jaw > 0.35 or w.size > 1.2): bite_wait = 0.09; rampage.eat(other[0]); Sfx.play("snap", -9.0, lerpf(1.2, 0.7, w.fat)); w.snap_target = null
		return
	w.snap_target = best
	if best and bite_wait <= 0.0 and bd < w.unit * 1.25 and w.jaw > 0.35:
		bite_wait = 0.09
		_eat(best); Sfx.play("snap", -9.0, lerpf(1.2, 0.8, w.fat)); w.snap_target = null

## Food he can't swallow yet gets shoved along by his nose and rolls off to one side. A soft bump, never a stop.
func _nudge(f: Food, n: Vector2, over: float) -> void:
	var off := n.rotated(-0.5 if n.cross(weasel.forward()) >= 0.0 else 0.5) * over * 0.9
	var at := Vector2(f.position.x, f.position.z) + off
	if weasel.chain[Weasel.TRUNK].length() < Garden.RADIUS: at = at.limit_length(Garden.RADIUS - f.r)
	f.position = Vector3(at.x, f.position.y, at.y)
	weasel.chain[Weasel.TRUNK] -= n * over * 0.25
	if f.bump <= 0.0:
		f.bump = 1.0; weasel.boop(); Sfx.play("boing", -12.0, 1.4)
		if too_big_wait <= 0.0: hud.note("Too big... for now"); too_big_wait = 2.5
	f.bump = maxf(f.bump, 0.05)   # still touching: same bump

func _collide(dt: float) -> void:
	var w := weasel
	self_wait = maxf(self_wait - dt, 0.0)
	var hr := w.unit * 1.15
	for s: Dictionary in garden.solids.duplicate():
		if w.chain[20].length() > Garden.RADIUS + w.body_length(): break
		var mouthful: float = 2.7 if s.kind == "tree" else s.r * 1.1
		if mouthful < w.unit * 2.75 and w.size > 1.0:
			if (Vector2(s.node.position.x, s.node.position.z) - w.chain[Weasel.TRUNK]).length() < s.r + w.unit * 4.4: _eat_scenery(s, mouthful)
			continue
		var c := Vector2(s.node.position.x, s.node.position.z)
		var h := w.chain[Weasel.TRUNK] + w.forward() * w.unit * 0.9
		var d := h - c; var gap: float = d.length() - s.r - hr
		var n := d.normalized()
		if gap < 0.0:
			if s.kind != "tree" and s.r < w.radius() * 0.62:         # big enough to boot the scenery about
				if s.vel.length() < 0.5: Sfx.any("thud", 3, -6.0, 1.3); shake = maxf(shake, 0.12); w.pulse_v[Weasel.HEAD - 4] += 0.8
				s.vel = -n * maxf(w.speed, 1.0) * 1.25
			else:
				w.chain[Weasel.TRUNK] -= n * gap
				if w.vel.dot(n) < -0.2 and w.stun <= 0.0: _thump(s, n, Vector3(c.x + n.x * s.r, w.unit * 2.0, c.y + n.y * s.r))
		for j in range(0, Weasel.TRUNK - 2, 2):                       # soft flanks squeeze past
			var q := w.chain[j] - c; var br: float = s.r + lerpf(1.0, w.girth, w._prof[j + Weasel.TAIL]) * w.unit * 0.86
			if q.length() < br:
				if s.kind != "tree" and s.r < w.radius() * 0.62: s.vel = -q.normalized() * 1.5; continue
				var mv := q.normalized() * (br - q.length()) * 0.55
				w.chain[j] += mv; w.chain[j + 1] += mv
	var at := w.chain[Weasel.TRUNK]; var edge := City.BOUNDS.grow(-w.unit * 1.5); var kept := at.clamp(edge.position, edge.end)
	if kept != at and edge_wait <= 0.0: edge_wait = 6.0; hud.note("That's the end of the test street!")
	edge_wait -= dt
	if kept != at: w.chain[Weasel.TRUNK] = kept; w.vel -= (at - kept).normalized() * maxf(w.vel.dot((at - kept).normalized()), 0.0)
	if self_wait <= 0.0 and w.speed > 0.4 * w.cruise():
		var m2 := Vector2(w.mouth_pos().x, w.mouth_pos().z)
		for j in range(0, Weasel.TRUNK - 17):
			if m2.distance_to(w.chain[j]) < lerpf(1.0, w.girth, w._prof[j + Weasel.TAIL]) * w.unit * 0.68 and w.forward().dot(w.chain[j] - m2) > 0.0:
				self_wait = 2.5; var n := (m2 - w.chain[j]).normalized()
				w.bounce(n, 0.8); w.health = maxf(w.health - 0.1, 0.1); w.jaw = 0.8; w.pulse_v[j + Weasel.TAIL] += 3.0
				hud.toast("OW!"); hud.note("That was your own bum"); _voice("squeak", 3, -3.0); Sfx.play("snap", -5.0); shake = 0.35; buzz(70); break

func _eat_scenery(s: Dictionary, r: float) -> void:
	garden.solids.erase(s); var n: Node3D = s.node; var from := n.global_transform
	gulp(r / weasel.unit, {"tree": "Tree", "rock": "Boulder"}.get(s.kind, "Tree stump"), Color(0.5, 0.55, 0.35)); Sfx.any("crunch", 3, -8.0, 0.9)
	var tw := create_tween(); tw.tween_method(func(t: float) -> void: n.global_transform = Transform3D(from.basis.scaled(Vector3.ONE * (1.0 - t * 0.93)), from.origin.lerp(weasel.mouth_pos(), t * t)), 0.0, 1.0, 0.18); tw.tween_callback(n.queue_free)

func _thump(s: Dictionary, n: Vector2, at: Vector3) -> void:
	weasel.bounce(n)
	weasel.health = maxf(weasel.health - 0.1, 0.1)
	hud.hurt = 1.0
	shake = 0.45; buzz(80)
	Sfx.any("thud", 3, -1.0, 1.0); Sfx.play("boing", lerpf(-14.0, -4.0, weasel.fat), lerpf(1.4, 0.75, weasel.fat)); _voice("squeak", 3, -6.0)
	_puff(at, 8, weasel.unit * 2.2)
	if s.has("shake"): s.shake = 1.0

# ------------------------------------------------------------------------------------ camera

func _camera(dt: float) -> void:
	var w := weasel
	var size := get_viewport().get_visible_rect().size
	var aspect := size.x / size.y
	cam_hold = maxf(cam_hold - dt, 0.0)
	if cam_hold <= 0.0 and w.speed > 0.2 * w.cruise():               # drifts round behind him, never fights the thumb
		var diff := wrapf(w.yaw + PI - cam_yaw, -PI, PI)
		cam_yaw += diff * clampf(1.0 - absf(diff) / PI, 0.0, 1.0) * dt * 0.75
	var want := w.unit_at(w.size_shown) * lerpf(47.0, 37.0, w.fat) * (1.10 if w.sprint else 1.0)
	cam.fov = 42.0 if aspect >= 1.0 else 58.0
	var tall := clampf((1.0 - aspect) / 0.5, 0.0, 1.0)              # a narrow screen needs all of him in the middle of it
	want *= lerpf(1.0, lerpf(1.10, 1.58, w.fat), tall)
	cam_dist += (want - cam_dist) * (1.0 - exp(-dt * 2.6))
	var ahead := Vector3(w.vel.x, 0, w.vel.y) * lerpf(0.16, 0.05, tall)
	var goal := w.node_pos(38).lerp(w.node_pos(26), tall) * 0.65 + w.head_pos() * 0.35 + ahead
	goal.y = w.unit * lerpf(2.2, 3.6, w.fat)
	show_off = maxf(show_off - dt, 0.0)
	if show_off > 0.0: var sk := smoothstep(0.0, 0.6, show_off); goal += (show_at - goal).limit_length(cam_dist * 0.30) * sk; cam_dist += want * 0.45 * sk * dt * 2.6          # step back for the big finish
	cam_focus = cam_focus.lerp(goal, 1.0 - exp(-dt * 8.0))
	var pitch := cam_pitch - 0.10 * smoothstep(1.4, 2.6, w.size_shown)          # a giant deserves a skyline
	var dir := Vector3(sin(cam_yaw) * cos(pitch), sin(pitch), cos(cam_yaw) * cos(pitch))
	var p := cam_focus + dir * cam_dist
	var flat_ := Vector2(p.x, p.z)
	var indoors := (1.0 - smoothstep(22.0, 27.0, Vector2(cam_focus.x, cam_focus.z).length())) * (1.0 - smoothstep(0.4, 0.6, w.unit))     # keeps out of the hedge
	if indoors > 0.0 and flat_.length() > Garden.RADIUS + 0.4: var q := flat_.normalized() * (Garden.RADIUS + 0.4); p = p.lerp(Vector3(q.x, p.y + (flat_.length() - (Garden.RADIUS + 0.4)) * 0.8, q.y), indoors)
	shake = maxf(shake - dt * 1.4, 0.0)
	var k := shake * shake * hud.shake_amount * cam_dist * 0.10
	var t := Time.get_ticks_msec() * 0.001
	cam.look_at_from_position(p, cam_focus)
	cam.position += Vector3(sin(t * 61.0), sin(t * 73.0 + 1.0), sin(t * 53.0 + 2.0)) * k
	cam.near = cam_dist * 0.04; cam.far = 420.0 + cam_dist * 8.0
	garden.env.fog_depth_begin = cam_dist * 1.25 + 8.0; garden.env.fog_depth_end = cam_dist * 7.0 + 90.0          # the bigger he is, the further he sees
	garden.sun.directional_shadow_max_distance = maxf(cam_dist * 2.6, 12.0)
	RenderingServer.global_shader_parameter_set("focus", Vector4(cam_focus.x, cam_focus.y, cam_focus.z, w.unit * 11.0))

func _blobs() -> void:
	var a := PackedVector4Array()
	for i in 11:
		var n := Weasel.TAIL + 1 + int(i * 3.75)
		var p := weasel.node_pos(n); var r := lerpf(1.0, weasel.girth, weasel._prof[n]) * weasel.unit
		a.append(Vector4(p.x, p.y, p.z, r))
	var h := weasel.head_pos(); a.append(Vector4(h.x, h.y, h.z, weasel.unit * 1.15))
	for m in garden.blob_mats: m.set_shader_parameter("blob", a)

func _watch_fps(dt: float) -> void:
	warm += dt
	if not auto_quality or warm < 4.0 or not OS.has_feature("mobile"): return
	slow_for = slow_for + dt if Engine.get_frames_per_second() < 50.0 else maxf(slow_for - dt * 2.0, 0.0)
	if slow_for > 2.0 and quality < QUALITY.size() - 1: set_quality(quality + 1); slow_for = -3.0
