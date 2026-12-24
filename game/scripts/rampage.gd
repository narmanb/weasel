class_name Rampage
extends Node3D
## What happens when the weasel meets the street: gulped cars, gnawed walls, falling houses, flying neighbours.

const WALL_CRUMB := {"brick": Color(0.70, 0.34, 0.22), "blue": Color(0.45, 0.62, 0.72), "cream": Color(0.90, 0.84, 0.68), "bungalow": Color(0.88, 0.74, 0.42), "shop": Color(0.70, 0.36, 0.25), "tower": Color(0.74, 0.70, 0.63)}
var game: Node
var city: City
var crowd: Crowd
var w: Weasel
var aim := Node3D.new()                 # what his head turns towards
var gnaw_wait := 0.0
var crush_wait := 0.0
var crush_i := 0
var crunch_wait := 0.0
var smash_wait := 0.0
var gnawing := 0.0                      # > 0 while he has a mouthful of architecture
var house_bill := 0
var dust: Array[CPUParticles3D] = []
var dust_i := 0
var rocks: Array[CPUParticles3D] = []
var rock_i := 0
var geyser: CPUParticles3D
var billows: Array[CPUParticles3D] = []      # the big rolling clouds, kept for things that fall down
var billow_i := 0
var falling: Array[Building] = []
var fall_puff := 0.0
var boast := 0.0
var scar_mat: ShaderMaterial

func setup(g: Node) -> void:
	scar_mat = g.garden.mat("res://shaders/scar.gdshader"); scar_mat.set_shader_parameter("mats", load("res://assets/textures/materials.png"))
	game = g; w = g.weasel; city = City.new(); add_child(city); city.setup(g.garden); crowd = Crowd.new(); add_child(crowd); add_child(aim)
	city.building_ready.connect(func(b: Building) -> void: b.crumbled.connect(_crumb); b.falling.connect(_falls); b.landed.connect(_lands))
	var puff: Mesh = g.puffs[0].mesh; var parts: Dictionary = city.street_parts
	var swell := Curve.new(); swell.add_point(Vector2(0, 0.25)); swell.add_point(Vector2(0.15, 0.8)); swell.add_point(Vector2(1, 1.35))
	var fade := Gradient.new(); fade.offsets = PackedFloat32Array([0.0, 0.1, 0.5, 1.0]); fade.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.85), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
	for i in 5:
		var c := CPUParticles3D.new(); c.mesh = puff; c.one_shot = true; c.emitting = false; c.explosiveness = 0.8; c.lifetime = 2.3; c.amount = 22; c.direction = Vector3.UP; c.spread = 88.0; c.scale_amount_curve = swell; c.color_ramp = fade; c.damping_min = 2.0; c.damping_max = 5.0
		c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(c); dust.append(c)
	var roll := Curve.new(); roll.add_point(Vector2(0, 0.45)); roll.add_point(Vector2(0.10, 1.0)); roll.add_point(Vector2(1, 1.5))
	for i in 4:
		var c := CPUParticles3D.new(); c.mesh = puff; c.one_shot = true; c.emitting = false; c.explosiveness = 0.86; c.lifetime = 4.2; c.amount = 24; c.direction = Vector3.UP; c.spread = 66.0; c.scale_amount_curve = roll; c.color_ramp = fade; c.damping_min = 3.0; c.damping_max = 7.0
		c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(c); billows.append(c)
	var shrink := Curve.new(); shrink.add_point(Vector2(0, 1)); shrink.add_point(Vector2(0.75, 0.9)); shrink.add_point(Vector2(1, 0))
	var lump: Mesh = parts["rubble_a"].duplicate(); var lm := StandardMaterial3D.new(); lm.vertex_color_use_as_albedo = true; lm.roughness = 0.95; lump.surface_set_material(0, lm)
	for i in 5:
		var c := CPUParticles3D.new(); c.mesh = lump; c.one_shot = true; c.emitting = false; c.explosiveness = 0.92; c.lifetime = 1.1; c.amount = 14; c.direction = Vector3.UP; c.spread = 70.0; c.scale_amount_curve = shrink; c.angular_velocity_max = 600.0; c.particle_flag_rotate_y = true; add_child(c); rocks.append(c)
	geyser = CPUParticles3D.new(); geyser.mesh = puff; geyser.emitting = false; geyser.amount = 46; geyser.lifetime = 1.1; geyser.direction = Vector3.UP; geyser.spread = 9.0; geyser.initial_velocity_min = 13.0; geyser.initial_velocity_max = 19.0; geyser.gravity = Vector3.DOWN * 30.0; geyser.scale_amount_min = 0.5; geyser.scale_amount_max = 1.1; geyser.scale_amount_curve = swell; geyser.color = Color(0.75, 0.90, 1.0, 0.75); geyser.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(geyser)

func start() -> void: crowd.setup(game, city)       # needs the camera to exist

func tick(dt: float) -> void:
	city.tick(dt, w, game.cam, game.cam_dist)
	crowd.tick(dt, w)
	gnaw_wait -= dt; crush_wait -= dt; crunch_wait -= dt; smash_wait -= dt; gnawing = maxf(gnawing - dt, 0.0)
	fall_puff -= dt; boast -= dt
	if fall_puff <= 0.0 and not falling.is_empty():
		fall_puff = 0.22
		for b in falling:
			if is_instance_valid(b) and b.state == Building.SINK: var h := Vector2(b.box.size.x, b.box.size.z) * 0.5; _dust(Vector3(b.rest.origin.x, 0.8, b.rest.origin.z), Vector3(h.x, 0.6, h.y), 5.0, 9.0, 12); game.shake = maxf(game.shake, _near(b.rest.origin) * 0.42)
		falling = falling.filter(func(b: Variant) -> bool: return is_instance_valid(b) and b.state in [Building.SINK, Building.TOPPLE])

func _near(p: Vector3) -> float: return clampf(1.25 - p.distance_to(w.head_pos()) / (30.0 + game.cam_dist * 2.0), 0.0, 1.0)

# ----------------------------------------------------------------------------------------- mouthfuls

func edible(r: float) -> bool: return r < w.unit * 2.75

## The tastiest thing in reach: [what, distance]. Also hoovers up small fry on the way past.
func scan(m: Vector3, fwd: Vector2) -> Array:
	var best: Variant = null; var bd := 1e9; var u := w.unit; var m2 := Vector2(m.x, m.z); var extra := 0; var centre := Vector3.ZERO
	for t: City.Thing in city.close.duplicate():
		if t.gone or not edible(t.r) or (City.KINDS[t.kind].has("house") and t.kind == "tower"): continue
		var n := t.nearest(m2); var c := Vector3(n.x, t.y + minf(t.r * 0.8, m.y), n.y); var to := c - m; to.y *= 0.25; var d := to.length() - minf(t.r, u * 2.0) * 0.75
		if d > u * 4.6: continue
		if d > u * 1.2 and absf(fwd.angle_to(Vector2(to.x, to.z))) > 1.35: continue
		if t.r < u * 1.0 and d < u * 2.0 and extra < 4 and w.size > 1.0: extra += 1; eat_thing(t, extra > 1); continue
		if d < bd: bd = d; best = t; centre = c
	if edible(0.78):
		for p: Crowd.Person in crowd.folk.duplicate():
			if p.safe > 0.0: continue
			var c := p.pos3() + Vector3.UP * minf(1.6, m.y); var to := c - m; to.y *= 0.25; var d := to.length() - 0.7
			if d > u * 4.6 or (d > u * 1.2 and absf(fwd.angle_to(Vector2(to.x, to.z))) > 1.35): continue
			if u > 0.9 and d < u * 2.0 and extra < 5: extra += 1; eat_person(p); continue
			if d < bd: bd = d; best = p; centre = c
	if best != null: aim.global_position = centre
	return [best, bd]

func eat(what: Variant) -> void:
	if what is City.Thing: eat_thing(what)
	else: eat_person(what)

func eat_thing(t: City.Thing, quiet := false) -> void:
	var d: Dictionary = City.KINDS[t.kind]; var rel := t.r / w.unit; var worth := 1.7 if d.has("car") else (1.4 if d.has("house") else 1.0)
	var at := t.pos3()
	city.fly(t, clampf(0.10 + rel * 0.035, 0.11, 0.24))
	game.gulp(rel, "" if t.kind.begins_with("rubble") else d.name, d.crumb, worth, quiet)
	if d.has("car"): _sound("metal", 2, -3.0, 0.9); if randf() < 0.6: Sfx.play("alarm", -13.0, 1.0)
	elif d.has("house"): _sound("crunch", 3, 0.0, 0.6); Sfx.play("collapse", -6.0, 1.2); _dust(at + Vector3.UP * 2.0, Vector3(8, 2, 8), 9.0, 12.0, 20); _rocks(at + Vector3.UP * 4.0, d.crumb, 3.0, 26.0); game.shake = maxf(game.shake, 0.4); crowd.scare(t.at, 60.0)
	elif t.kind in ["picket", "boards", "shed", "bench"]: _sound("crunch", 3, -8.0, 1.5)
	elif t.kind == "hydrant": _geyser(at)
	elif t.kind in ["lamp", "sign", "bin", "bbq", "tramp", "shelter"]: _sound("metal", 2, -9.0, 1.4)

func eat_person(p: Crowd.Person) -> void:
	crowd.folk.erase(p); crowd.belly.append(p); var m := w.mouth_pos()
	game.gulp(0.8 / w.unit, ["Mr. Patterson", "Brenda", "Nan", "Middle manager"][p.kind] if randf() < 0.35 else "Neighbour", Color("ffd9b0"), 0.45, false)
	Sfx.play("scream%d" % [1, 3, 4, 2][p.kind], -6.0, 1.25); w.wrigglers.append(Vector2(0.0, randf() * 9.0))
	get_tree().create_timer(0.30).timeout.connect(func() -> void: Sfx.play("mmf", -5.0, randf_range(0.9, 1.2)))
	get_tree().create_timer(0.75).timeout.connect(func() -> void:                              # ptoo!
		var f := w.forward(); var o := w.mouth_pos(); var k := maxf(w.unit * 9.0, 6.0); Sfx.play("pop", -5.0); w.jaw = 0.8
		city.drop("shoe" if p.kind != 0 or randf() < 0.4 else "cap", o, maxf(1.0, w.unit * 1.2), Vector3(f.x * k + randf_range(-3, 3), 7.0 + k * 0.5, f.y * k + randf_range(-3, 3)), City.PAINT[randi() % 9]))
	if crowd.belly.size() >= 3 and randf() < 0.55: get_tree().create_timer(randf_range(1.0, 2.0)).timeout.connect(game._burp)

## A really good burp brings a few of them back up.
func burped() -> void:
	if crowd.belly.is_empty(): return
	var n := mini(crowd.belly.size(), randi_range(1, 3)); game._puff(w.mouth_pos(), 8, w.unit * 1.2, Color(0.80, 0.95, 0.80, 0.5))
	for i in n: get_tree().create_timer(0.05 + i * 0.22).timeout.connect(_ptoo.bind(i - (n - 1) * 0.5, i == n - 1))
	while crowd.belly.size() > 8: crowd.belly.pop_front()

func _ptoo(side: float, last: bool) -> void:
	if crowd.belly.is_empty(): return
	var m := w.mouth_pos(); var f := w.forward(); var k := randf_range(8.0, 11.0) + w.unit * 13.0; var p: Crowd.Person = crowd.belly.pop_front()
	p.wet = true; p.at = Vector2(m.x, m.z) + f * w.unit; p.y = maxf(m.y - 1.5, 0.3); p.down = 0.0; p.panic = 1.0; p.safe = 3.0; w.jaw = 0.9
	var a := f.rotated(side * 0.42 + randf_range(-0.12, 0.12)); crowd.launch(p, Vector3(a.x * k, randf_range(11, 15) + w.unit * 4.0, a.y * k)); crowd.folk.append(p)
	Sfx.play("pop", -2.0, randf_range(0.75, 0.95)); Sfx.any("scream", 4, -6.0, 1.1)
	if last: game.hud.note("Oh. They're fine.")

# ----------------------------------------------------------------------------------------- walls

## Teeth first, then sheer width: anything with walls he's big enough for ends up with a weasel-shaped hole.
func gnaw(_dt: float) -> void:
	var u := w.unit; var bite := u * 4.4; var m := w.mouth_pos(); var f2 := w.forward(); var f := Vector3(f2.x, 0, f2.y)
	for b in city.near_houses:
		if b.state != Building.STAND or u < b.tough or b.center().distance_to(Vector2(m.x, m.z)) > b.flat_r + bite * 1.6 + w.body_length(): continue
		if gnaw_wait <= 0.0:
			var hit := false
			for k: float in [0.6, 2.2, 3.8]:
				for y: float in [minf(0.8, u), bite * 0.55, bite * 1.05]:
					var p := m + f * u * k; p.y = y
					if b.solid_at(b.to_local(p)): hit = true; break
				if hit: break
			if hit:
				var c := m + f * u * 1.5; c.y = maxf(bite * 0.74, m.y * 0.7); var got := b.bite(c, bite)
				if got > 0.0: _bitten(b, got, c, bite)
		if crush_wait <= 0.0 and gnaw_wait > -0.4:                                 # his sides do the rest
			crush_i = (crush_i + 1) % 5; var j := Weasel.TAIL + 6 + crush_i * 7; var p := w.node_pos(j); var got := b.bite(p, w.radius() * 0.98)
			if got > 0.4: game.gain(b_gain(got) * 0.25); smash(b, p, got)
	if gnaw_wait <= 0.0: gnaw_wait = 0.02
	if crush_wait <= 0.0: crush_wait = 0.05

func b_gain(got: float) -> float: return pow(got, 1.0 / 3.0) / w.unit * 0.75

func _bitten(b: Building, got: float, at: Vector3, bite: float) -> void:
	gnaw_wait = 0.17; gnawing = 0.35; b.hint = Vector2(-sin(game.cam_yaw + 0.5), -cos(game.cam_yaw + 0.5))
	var col: Color = WALL_CRUMB[b.kind]; w.munch(0.4); w.swallow(0.32); w.speed *= 0.82; w.vel *= 0.82
	game.gulp_wall(b_gain(got), Building.TITLE[b.kind], col)
	_rocks(at, col, clampf(bite * 0.13, 0.25, 3.0), bite * 3.2); _dust(at, Vector3.ONE * bite * 0.4, bite * 0.7, bite * 0.9, 9, col.lerp(Color(0.85, 0.80, 0.70), 0.6))
	_sound("crunch", 3, -1.0, lerpf(1.15, 0.6, smoothstep(0.5, 3.0, w.unit)))
	if smash_wait <= 0.0 and randf() < 0.45: smash_wait = 0.5; Sfx.any("glass", 2, -8.0)
	game.shake = maxf(game.shake, 0.24); game.buzz(35); crowd.scare(Vector2(at.x, at.z), 26.0 + w.unit * 20.0)
	if randf() < 0.35: city.drop("rubble_b" if b.kind in ["brick", "shop"] else "rubble_a", at + Vector3.UP * bite * 0.4, clampf(bite * 0.22, 0.6, 3.0), Vector3(randf_range(-6, 6), 9, randf_range(-6, 6)))

func smash(b: Building, at: Vector3, got: float) -> void:
	gnaw_wait = maxf(gnaw_wait, 0.0)
	if crunch_wait > 0.0: return
	crunch_wait = 0.16; var r := w.radius(); _rocks(at, WALL_CRUMB[b.kind], clampf(r * 0.12, 0.2, 2.5), r * 3.0); _dust(at, Vector3.ONE * r * 0.5, r * 0.8, r, 6); _sound("crunch", 3, -8.0, 0.8); game.shake = maxf(game.shake, 0.12 + minf(got * 0.01, 0.1))

## Walls he can't eat yet still win.
func walls(_dt: float) -> void:
	var u := w.unit; var hr := u * 1.15
	for b in city.near_houses:
		if b.state != Building.STAND or u >= b.tough or b.center().distance_to(w.chain[20]) > b.flat_r + w.body_length(): continue
		var bas := b.transform.basis; var inv := b.transform.affine_inverse(); var s := b.walls
		for i in range(0, s.size(), 5):
			var a := Vector2(s[i], s[i + 1]); var ab := Vector2(s[i + 2], s[i + 3]) - a; var th := s[i + 4]; var l2 := maxf(ab.length_squared(), 0.0001)
			var hw := w.chain[Weasel.TRUNK] + w.forward() * u * 0.9; var h3 := inv * Vector3(hw.x, 0, hw.y); var h := Vector2(h3.x, h3.z); var q := a + ab * clampf((h - a).dot(ab) / l2, 0.0, 1.0); var d := h - q; var gap := d.length() - th - hr
			if gap < 0.0 and d.length() > 0.0001 and _stands(b, q):
				var n3 := bas * Vector3(d.x, 0, d.y); var n := Vector2(n3.x, n3.z).normalized(); w.chain[Weasel.TRUNK] -= n * gap
				if w.vel.dot(n) < -0.45 * w.cruise() and w.stun <= 0.0:
					game._thump({}, n, Vector3(hw.x - n.x * hr, u * 2.0, hw.y - n.y * hr))
					if w.size > 0.6 and game.too_big_wait <= 0.0: game.hud.note("Too tough... for now"); game.too_big_wait = 2.5
				elif w.vel.dot(n) < 0.0: w.vel -= n * w.vel.dot(n)
			for j in range(0, Weasel.TRUNK - 2, 3):
				var c3 := inv * Vector3(w.chain[j].x, 0, w.chain[j].y); var c := Vector2(c3.x, c3.z); var k := a + ab * clampf((c - a).dot(ab) / l2, 0.0, 1.0); var e := c - k; var br: float = th + lerpf(1.0, w.girth, w._prof[j + Weasel.TAIL]) * u * 0.80
				if e.length() < br and e.length() > 0.0001 and _stands(b, k): var mv := bas * Vector3(e.x, 0, e.y).normalized() * (br - e.length()) * 0.5; w.chain[j] += Vector2(mv.x, mv.z); w.chain[j + 1] += Vector2(mv.x, mv.z)

func _stands(b: Building, q: Vector2) -> bool: return not b.touched or b.solid_at(Vector3(q.x, 0.9, q.y))

# ----------------------------------------------------------------------------------------- bumping into things

func bumps(_dt: float) -> void:
	var u := w.unit; var hr := u * 1.15; var h := w.chain[Weasel.TRUNK] + w.forward() * u * 0.9; var rad := w.radius(); var long := w.body_length() * 0.55
	for t in city.close:
		if t.gone or t.home or t.y > u * 3.0: continue
		var ok := edible(t.r) and t.kind != "tower"
		if not ok and t.flat_ <= 0.0:
			var c := t.nearest(h); var d := h - c; var gap := d.length() - t.hit - hr
			if gap < 0.0 and d.length() > 0.0001:
				var n := d.normalized()
				if t.loose:
					if t.vel.length() < 0.5: w.boop(); Sfx.play("boing", -13.0, 1.4); if game.too_big_wait <= 0.0: game.hud.note("Too big... for now"); game.too_big_wait = 2.5
					city.shove(t, -n.rotated(0.4 if n.cross(w.forward()) < 0.0 else -0.4) * maxf(w.speed, 1.5) * 1.15); t.at -= n * -gap * 0.6
				else:
					w.chain[Weasel.TRUNK] -= n * gap
					if City.KINDS[t.kind].has("soft"): w.vel -= n * minf(w.vel.dot(n), 0.0); if t.wob <= 0.0 and w.speed > w.cruise() * 0.3: w.boop(); t.wob = 1.0; city.stir(t); Sfx.any("step", 3, -8.0, 0.6)
					elif w.vel.dot(n) < -0.45 * w.cruise() and w.stun <= 0.0: game._thump({}, n, Vector3(c.x + n.x * t.hit, u * 2.0, c.y + n.y * t.hit)); _alarm(t); t.wob = 1.0; city.stir(t)
					elif w.vel.dot(n) < 0.0: w.vel -= n * w.vel.dot(n)
		if t.at.distance_to(w.chain[20]) > long + rad + t.hit + t.half: continue
		for j in range(0, Weasel.TRUNK - 5, 4):
			var br: float = lerpf(1.0, w.girth, w._prof[j + Weasel.TAIL]) * u * 0.80; var c := t.nearest(w.chain[j]); var e: Vector2 = w.chain[j] - c; var l := e.length()
			if l > br + t.hit * 0.7: continue
			if ok or t.flat_ > 0.0:
				if t.flat_ > 0.0: break
				if t.r < rad * 0.85 and l < br * 0.75: _flatten(t)
				elif t.kind != "tree" and not t.loose: t.at -= e.normalized() * (br + t.hit * 0.7 - l) * 0.3; city.shift(t); city._show(t)
				elif t.loose and t.vel.length() < 2.0: city.shove(t, -e.normalized() * (2.0 + w.speed * 0.4))
				break
			elif l > 0.0001 and not t.loose: var mv := e / l * (br + t.hit * 0.7 - l) * 0.5; w.chain[j] += mv; w.chain[j + 1] += mv
	for p in crowd.folk:
		if p.y > 0.0 or p.down > 0.0 or p.at.distance_to(w.chain[20]) > long + rad + 1.0: continue
		for j in range(0, Weasel.TRUNK + 1, 4):
			var br: float = lerpf(1.0, w.girth, w._prof[j + Weasel.TAIL]) * u * 0.9 + 0.35; var e := p.at - w.chain[j]
			if e.length() < br and w.speed > 1.5:
				if j < Weasel.TRUNK - 6 or not edible(p.r): var k := 3.0 + w.speed * 0.5; e = e.normalized() * k; crowd.launch(p, Vector3(e.x, 7.0 + minf(w.speed * 0.35, 9.0), e.y)); Sfx.play("boing", -10.0, 1.2); crowd._cry(p, false)
				break

func _flatten(t: City.Thing) -> void:
	var car: bool = City.KINDS[t.kind].has("car"); city.squash(t); if City.KINDS[t.kind].has("house"): t.r = 6.0
	if crunch_wait <= 0.0: crunch_wait = 0.10; _sound("metal" if car else "crunch", 2, -7.0, 0.85); game._puff(t.pos3() + Vector3.UP * 0.4, 6, maxf(t.r * 0.8, 0.5)); game.shake = maxf(game.shake, 0.08)
	if t.kind == "hydrant": _geyser(t.pos3())

func _alarm(t: City.Thing) -> void:
	if City.KINDS[t.kind].has("car") and not city.traffic.has(t): t.alarm = 4.0; Sfx.play_at("alarm", t.pos3(), -8.0); crowd.scare(t.at, 12.0)

func _geyser(at: Vector3) -> void:
	geyser.global_position = at; geyser.emitting = true; Sfx.play("splash", -6.0)
	get_tree().create_timer(7.0).timeout.connect(func() -> void: geyser.emitting = false)

# ----------------------------------------------------------------------------------------- collapse

func _crumb(at: Vector3, size: float, _kind: int) -> void:
	if randf() < 0.5: city.drop("rubble_a", at, size * randf_range(0.7, 1.2), Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)))
	if randf() < 0.4: _dust(at, Vector3.ONE, 1.6, 1.5, 4)

func _falls(b: Building) -> void:
	falling.append(b); fall_puff = 0.0; Sfx.play("collapse", lerpf(-12.0, 0.0, _near(b.position)), 0.7 if b.kind == "tower" else 1.0); crowd.scare(b.center(), 60.0)
	if b.kind == "tower": game.show_off = 3.4; game.show_at = Vector3(b.position.x + b.tip.x * 30.0, 12.0, b.position.z + b.tip.y * 30.0); game.hud.toast("TIMBERRRR!"); game.hud.note("There goes the office")
	for i in 5: _rocks(b.position + Vector3(randf_range(-6, 6), randf_range(3, b.height * 0.5), randf_range(-6, 6)), WALL_CRUMB[b.kind], 0.8, 9.0)

func _lands(b: Building, pts: PackedVector3Array, power: float) -> void:
	var tall := b.kind == "tower"; var near := _near(pts[0]); game.shake = maxf(game.shake, (0.95 if tall else 0.6) * near); game.buzz(220 if tall else 110)
	Sfx.any("thud", 3, lerpf(-12.0, 2.0, near), 0.45); Sfx.any("glass", 2, -6.0, 0.8); Sfx.any("crunch", 3, -2.0, 0.55)
	var left := clampf(1.0 - b.eaten / b.total, 0.15, 1.0); var h := Vector2(b.box.size.x, b.box.size.z) * 0.5; var brick := b.kind in ["brick", "shop"]
	for i in pts.size():
		var p := pts[i]
		if i % 2 == 0 or not tall: _dust(p + Vector3.UP * 2.0, Vector3(h.x, 1.5, h.y), 8.0 * power, 11.0, 26)
		for n in int((7.0 if tall else 13.0) * left) + 1:
			var a := randf() * TAU; var q := p + Vector3(randf_range(-h.x, h.x), randf_range(0.5, 5.0), randf_range(-h.y, h.y))
			city.drop("rubble_b" if brick and randf() < 0.65 else "rubble_a", q, randf_range(1.0, 2.5) * (2.6 if tall else 1.0), Vector3(cos(a) * randf_range(2, 9), randf_range(5, 16), sin(a) * randf_range(2, 9)))
		var p2 := Vector2(p.x, p.z)
		for t in city.around(p2, h.x * 0.9):
			if not City.KINDS[t.kind].has("house") and not t.kind.begins_with("rubble"): city.squash(t)
		for o in city.near_houses:
			if o != b and tall and o.center().distance_to(p2) < o.flat_r + h.x: o.bite(p + Vector3.UP * 6.0, h.x * 1.15)
		for f in crowd.folk:
			if f.at.distance_to(p2) < h.length() + 5.0 and f.y <= 0.0: var e := (f.at - p2).normalized() * randf_range(8, 15); crowd.launch(f, Vector3(e.x, randf_range(10, 17), e.y))
	_scar(pts[0], h * 1.02, b.rotation.y)
	if tall:                                                                       # a cloud rolls out along the whole length of it
		for i in 4: get_tree().create_timer(0.02 + i * 0.09).timeout.connect(_crash.bind(pts[0].lerp(pts[-1], (i + 0.3) / 3.4), atan2(b.tip.x, b.tip.y), pts[0].distance_to(pts[-1]) * 0.16, h.x))
	else: _billow(pts[0] + Vector3.UP * 1.5, b.rest.basis.get_euler().y, Vector3(h.x, 1.5, h.y), 7.5, 13.0)
	house_bill += 1
	if house_bill % 10 == 0: game.hud.note("%d buildings and counting" % house_bill)
	if not tall and (boast <= 0.0 or b.kind == "shop"):
		boast = 6.0; game.hud.toast(["HOUSE DOWN!", "DEMOLISHED!", "OPEN PLAN!", "NO MORE MORTGAGE!"][house_bill % 4] if b.kind != "shop" else "BAKERY CLOSED!")
	crowd.scare(b.center(), 80.0)

func _crash(at: Vector3, yaw: float, half: float, wide: float) -> void:
	_billow(at + Vector3.UP * 3.0, yaw, Vector3(wide * 1.2, 4.0, half), 21.0, 40.0); _rocks(at + Vector3.UP * 5.0, WALL_CRUMB["tower"], 3.4, 34.0); Sfx.any("thud", 3, -4.0, 0.5); game.shake = maxf(game.shake, 0.9 * _near(at))

func _billow(at: Vector3, yaw: float, box: Vector3, size: float, speed: float) -> void:
	var c := billows[billow_i]; billow_i = (billow_i + 1) % billows.size(); c.global_position = at; c.rotation.y = yaw; c.emission_box_extents = box; c.color = Color(0.70, 0.62, 0.52, 1.0)
	c.scale_amount_min = size * 0.65; c.scale_amount_max = size * 1.2; c.initial_velocity_min = speed * 0.25; c.initial_velocity_max = speed; c.gravity = Vector3.UP * size * 0.10; c.restart()

func _scar(at: Vector3, h: Vector2, rot: float) -> void:
	var q := MeshInstance3D.new(); var p := PlaneMesh.new(); p.size = h * 2.3; q.mesh = p; q.material_override = scar_mat; q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; q.position = Vector3(at.x, 0.03, at.z); q.rotation.y = rot; add_child(q)

# ----------------------------------------------------------------------------------------- mess

func _sound(n: String, c: int, db: float, pitch: float) -> void: Sfx.any(n, c, db, pitch)

func _lin(c: Color) -> Color: var o := c.srgb_to_linear() * 1.7; o.a = 1.0; return o

func _dust(at: Vector3, box: Vector3, size: float, speed: float, n: int, col := Color(0.80, 0.75, 0.66)) -> void:
	var c := dust[dust_i]; dust_i = (dust_i + 1) % dust.size(); c.global_position = at; c.emission_box_extents = box; c.amount = n; c.color = Color(col, 0.62); c.scale_amount_min = size * 0.6; c.scale_amount_max = size * 1.15; c.initial_velocity_min = speed * 0.2; c.initial_velocity_max = speed; c.gravity = Vector3.UP * size * 0.12; c.restart()

func _rocks(at: Vector3, col: Color, size: float, speed: float) -> void:
	var c := rocks[rock_i]; rock_i = (rock_i + 1) % rocks.size(); c.global_position = at; var mix_ := Gradient.new(); mix_.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT; mix_.offsets = PackedFloat32Array([0.0, 0.3, 0.55, 0.8]); mix_.colors = PackedColorArray([_lin(col), _lin(Color(0.80, 0.75, 0.66)), _lin(Color(0.60, 0.42, 0.26)), _lin(col.darkened(0.35))]); c.color_initial_ramp = mix_; c.scale_amount_min = size * 0.3; c.scale_amount_max = size; c.initial_velocity_min = speed * 0.4; c.initial_velocity_max = speed; c.gravity = Vector3.DOWN * maxf(speed * 2.6, 26.0); c.restart()
