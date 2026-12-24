class_name Hud
extends Control
## Weight card, health, toasts, touch controls and the test panel. Everything is drawn, everything scales.

var game: Node
var big: Font = load("res://assets/fonts/LilitaOne.woff2")
var txt: Font = load("res://assets/fonts/Fredoka-SemiBold.woff2")
var stick := Vector2.ZERO
var sprinting := false
var pad_used := false
var shake_amount := 1.0
var footstep_rumble := false
var hurt := 0.0
var _look := Vector2.ZERO
var _stick_id := -1
var _stick_at := Vector2.ZERO
var _stick_now := Vector2.ZERO
var _sprint_id := -1
var _look_id := -1
var _toast := ""
var _toast_t := 9.0
var _note := ""
var _note_t := 9.0
var _floats: Array[Dictionary] = []
var _bar := 0.0
var _health := 1.0
var _panel: PanelContainer
var _open: Button
var _qbtn: Button
var _pulse := 0.0

const CREAM := Color("fff4dc")
const INK := Color(0.19, 0.11, 0.07)
const CARD := Color(0.20, 0.12, 0.08, 0.72)
const GOLD := Color("ffc53d")

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_build_panel()
	resized.connect(_layout); get_viewport().size_changed.connect(_layout); _layout()

func u() -> float: return minf(size.x, size.y) / 720.0
func safe() -> Rect2:
	var full := Vector2(DisplayServer.window_get_size()); if full.x < 1.0: return Rect2(Vector2.ZERO, size)
	var r := Rect2(DisplayServer.get_display_safe_area()) if OS.has_feature("mobile") else Rect2(Vector2.ZERO, full)
	var k := size.x / full.x
	return Rect2(r.position * k, r.size * k).intersection(Rect2(Vector2.ZERO, size))
func sprint_pos() -> Vector2: var s := safe(); return s.end - Vector2(120, 125) * u()
func take_look() -> Vector2: var l := _look; _look = Vector2.ZERO; return l

func toast(t: String) -> void: _toast = t; _toast_t = 0.0
func note(t: String) -> void: _note = t; _note_t = 0.0
func floater(t: String, at: Vector3, c: Color) -> void:
	_floats.append({"t": t, "p": at, "a": 0.0, "c": c.lerp(Color.WHITE, 0.55), "x": randf_range(-20, 20)})
	if _floats.size() > (6 if game.weasel.size < 0.8 else 3): _floats.pop_front()

func _style(c: Color, r: float, border := Color.TRANSPARENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = c; s.set_corner_radius_all(int(r)); s.corner_detail = 12; s.anti_aliasing_size = 1.2
	if border.a > 0.0: s.set_border_width_all(int(3 * u())); s.border_color = border
	return s

func _button(t: String, f: Callable) -> Button:
	var b := Button.new(); b.text = t; b.focus_mode = FOCUS_NONE; b.pressed.connect(f); b.pressed.connect(func() -> void: Sfx.play("tap", -8.0)); return b

func _build_panel() -> void:
	_open = _button("Test tools", func() -> void: _panel.visible = not _panel.visible); add_child(_open)
	_panel = PanelContainer.new(); _panel.visible = false; add_child(_panel)
	var v := VBoxContainer.new(); _panel.add_child(v)
	var g := GridContainer.new(); g.columns = 3; v.add_child(g)
	for i in Weasel.TIERS.size():
		var s: float = [0.0, 0.16, 0.31, 0.48, 0.66, 0.85, 1.0, 1.36, 1.7, 2.1, 2.5, 2.85][i]
		g.add_child(_button(Weasel.TIERS[i], func() -> void: game.set_size_test(s)))
	var j := HBoxContainer.new(); v.add_child(j)
	for d in [["To the yard", Vector2(0, -1), 0.4], ["To the street", Vector2(0, 45), 1.2], ["To the tower", Vector2(118, 46), 0.75]]: j.add_child(_button(d[0], func() -> void: game.jump_to(d[1], d[2])))
	_qbtn = _button("", func() -> void: game.auto_quality = false; game.set_quality((game.quality + 1) % 4)); v.add_child(_qbtn)
	v.add_child(_button("Self-driving weasel", func() -> void: game.autopilot = not game.autopilot))
	v.add_child(_button("Portrait / landscape", func() -> void: game.lock_rotation(size.x > size.y)))
	v.add_child(_button("Footstep rumble", func() -> void: footstep_rumble = not footstep_rumble; note("Footstep rumble " + ("on" if footstep_rumble else "off"))))

func _layout() -> void:
	if _panel == null or size.x < 8.0: return
	var k := u(); var th := Theme.new(); th.default_font = txt; th.default_font_size = int(23 * k)
	for st in [["normal", Color(0.29, 0.18, 0.12, 0.92)], ["hover", Color(0.38, 0.24, 0.15, 0.95)], ["pressed", Color("d9822b")]]:
		var b := _style(st[1], 16 * k); b.content_margin_left = 16 * k; b.content_margin_right = 16 * k; b.content_margin_top = 9 * k; b.content_margin_bottom = 9 * k; th.set_stylebox(st[0], "Button", b)
	th.set_color("font_color", "Button", CREAM); th.set_color("font_hover_color", "Button", Color.WHITE); th.set_color("font_pressed_color", "Button", Color.WHITE)
	var p := _style(CARD, 24 * k); p.set_content_margin_all(14 * k); th.set_stylebox("panel", "PanelContainer", p)
	for c in ["VBoxContainer", "GridContainer", "HBoxContainer"]: th.set_constant("separation", c, int(8 * k)); th.set_constant("h_separation", c, int(8 * k)); th.set_constant("v_separation", c, int(8 * k))
	theme = th
	var s := safe()
	_open.reset_size(); _panel.reset_size()
	_open.position = Vector2(s.end.x - _open.get_combined_minimum_size().x - 18 * k, s.position.y + 18 * k)
	_panel.position = Vector2(s.end.x - _panel.get_combined_minimum_size().x - 18 * k, _open.position.y + _open.get_combined_minimum_size().y + 10 * k)

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		var p: Vector2 = get_viewport().get_canvas_transform().affine_inverse() * e.position
		if e.pressed:
			pad_used = false
			if _open.get_global_rect().has_point(p) or (_panel.visible and _panel.get_global_rect().has_point(p)): return
			if p.distance_to(sprint_pos()) < 105 * u(): _sprint_id = e.index; sprinting = true
			elif p.x < size.x * 0.55 and _stick_id < 0: _stick_id = e.index; _stick_at = p; _stick_now = p
			elif _look_id < 0: _look_id = e.index
		else:
			if e.index == _stick_id: _stick_id = -1; stick = Vector2.ZERO
			if e.index == _sprint_id: _sprint_id = -1; sprinting = false
			if e.index == _look_id: _look_id = -1
	elif e is InputEventScreenDrag:
		if e.index == _stick_id:
			_stick_now = e.position; var r := 88.0 * u(); var d := _stick_now - _stick_at
			if d.length() > r * 1.25: _stick_at = _stick_now - d.normalized() * r * 1.25      # the base follows a wandering thumb
			d = (_stick_now - _stick_at) / r; stick = Vector2.ZERO if d.length() < 0.12 else d.limit_length(1.0)
		elif e.index == _look_id: _look += e.relative / u() * Vector2(0.0062, 0.0040)

func _process(dt: float) -> void:
	_toast_t += dt; _note_t += dt; hurt = maxf(hurt - dt * 1.6, 0.0); _pulse = maxf(_pulse - dt * 3.0, 0.0)
	var w: Weasel = game.weasel
	var t := w.tier(); var a: float = Weasel.TIER_AT[t]; var last := Weasel.TIERS.size() - 1; var b: float = Weasel.TIER_AT[t + 1] if t < last else a + 0.15
	var want := clampf((w.size - a) / (b - a), 0.0, 1.0)
	if want > _bar + 0.001 and _pulse <= 0.0: _pulse = 1.0
	_bar = want if want < _bar - 0.2 else lerpf(_bar, want, 1.0 - exp(-dt * 7.0))
	_health = lerpf(_health, w.health, 1.0 - exp(-dt * 8.0))
	for f in _floats: f.a += dt
	_floats = _floats.filter(func(f: Dictionary) -> bool: return f.a < 1.0)
	_qbtn.text = "Fur: %s%s  |  %d fps" % [game.QUALITY[game.quality].n, " (auto)" if game.auto_quality else "", Engine.get_frames_per_second()]
	queue_redraw()

func weight(m: float) -> String:
	if m < 1.0: return "%d g" % int(m * 1000.0)
	if m < 10.0: return "%.2f kg" % m
	if m < 100.0: return "%.1f kg" % m
	if m < 1000.0: return "%d kg" % int(m)
	if m < 1e5: return "%.1f tonnes" % (m / 1000.0)
	if m < 1e6: return "%d tonnes" % int(m / 1000.0)
	if m < 1e9: var n := int(m / 1000.0); return "%d,%03d tonnes" % [n / 1000, n % 1000] if n < 1000000 else "%.1f million tonnes" % (n / 1e6)
	return "%.2e kg" % m

func _text(f: Font, s: String, at: Vector2, px: float, col: Color, outline := 0.0, align := 0) -> void:
	var n := int(px); var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x
	at.x -= w * align * 0.5
	if outline > 0.0: draw_string_outline(f, at + Vector2(0, outline * 0.35), s, HORIZONTAL_ALIGNMENT_LEFT, -1, n, int(outline * 2.0), Color(INK, col.a))
	draw_string(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, n, col)

func _draw() -> void:
	if size.x < 8.0: return
	var k := u(); var s := safe(); var w: Weasel = game.weasel
	# weight card
	var o := s.position + Vector2(18, 18) * k; var cw := 318.0 * k; var ch := 128.0 * k
	draw_style_box(_style(CARD, 26 * k), Rect2(o, Vector2(cw, ch)))
	_text(big, weight(w.mass if w.size_shown >= w.size - 0.01 else Weasel.mass_at(w.size_shown)), o + Vector2(20, 47) * k, 40 * k * (1.0 + _pulse * 0.06), CREAM)
	_text(txt, Weasel.TIERS[w.tier()], o + Vector2(20, 76) * k, 23 * k, GOLD)
	var br := Rect2(o + Vector2(20, 90) * k, Vector2(cw - 40 * k, 20 * k))
	draw_style_box(_style(Color(0, 0, 0, 0.38), 10 * k), br)
	if _bar > 0.02: draw_style_box(_style(Color("ff9d2e").lerp(Color("ffe08a"), _pulse), 10 * k), Rect2(br.position, Vector2(maxf(br.size.x * _bar, 20 * k), br.size.y))); draw_style_box(_style(Color(1, 1, 1, 0.28), 4 * k), Rect2(br.position + Vector2(8, 4) * k, Vector2(maxf(br.size.x * _bar - 16 * k, 4 * k), 5 * k)))
	# health: a heart that empties
	var hc := o + Vector2(cw + 44 * k, 36 * k); var hr := 23.0 * k * (1.0 + hurt * 0.35 * absf(sin(hurt * 14.0)))
	_heart(hc, hr * 1.18, CARD); _heart(hc, hr, Color(0.35, 0.10, 0.10)); _heart(hc, hr, Color("f0464f"), 1.0 - _health)
	# toasts
	var cx := size.x * 0.5; var ty := s.position.y + s.size.y * (0.27 if size.x < size.y else 0.25)
	var shout := _toast_t < 1.9 or _note_t < 2.2
	for f in _floats:
		var c: Camera3D = game.cam
		if c.is_position_behind(f.p): continue
		var p := c.unproject_position(f.p) + Vector2(f.x * k, -70.0 * k * (1.0 - pow(1.0 - f.a, 2.0)))
		if shout and absf(p.y - ty - 10 * k) < 85 * k: continue   # never scribble over the big news
		_text(big, f.t, p, 27 * k * (0.7 + 0.3 * smoothstep(0.0, 0.12, f.a)), Color(f.c, 1.0 - smoothstep(0.6, 1.0, f.a)), 5 * k, 1)
	if _toast_t < 1.9:
		var g := _toast_t; var pop := 1.0 + 0.55 * exp(-g * 9.0) * cos(g * 26.0); var al := 1.0 - smoothstep(1.45, 1.9, g)
		var px := minf(78.0 * k, size.x / maxf(_toast.length(), 6) * 1.55)
		draw_set_transform(Vector2(cx, ty), sin(g * 9.0) * 0.03 * exp(-g * 3.0), Vector2.ONE * pop); _text(big, _toast, Vector2.ZERO, px, Color(GOLD, al), 9 * k, 1); draw_set_transform(Vector2.ZERO)
	if _note_t < 2.2: var al := smoothstep(0.0, 0.15, _note_t) * (1.0 - smoothstep(1.8, 2.2, _note_t)); _text(txt, _note, Vector2(cx, ty + 48 * k), 30 * k, Color(CREAM, al), 6 * k, 1)
	if hurt > 0.0: draw_rect(Rect2(Vector2.ZERO, size), Color(0.9, 0.1, 0.05, 0.16 * hurt))
	if pad_used: return
	# touch controls
	var at := _stick_at if _stick_id >= 0 else Vector2(s.position.x + 150 * k, s.end.y - 145 * k); var al := 1.0 if _stick_id >= 0 else 0.55
	draw_circle(at, 92 * k, Color(CARD, 0.34 * al), true, -1, true); draw_arc(at, 92 * k, 0, TAU, 64, Color(CREAM, 0.55 * al), 4 * k, true)
	var kn := at + stick * 62 * k; draw_circle(kn, 42 * k, Color(CREAM, 0.85 * al), true, -1, true); _paw(kn, 22 * k, Color(INK, 0.75 * al))
	var sp := sprint_pos(); var on := sprinting; var sr := (70.0 if on else 76.0) * k
	draw_circle(sp + Vector2(0, 5 * k), sr, Color(INK, 0.35), true, -1, true); draw_circle(sp, sr, Color("ff8a1f", 0.95) if on else Color("f39a3a", 0.80), true, -1, true); draw_arc(sp, sr - 3 * k, 0, TAU, 64, Color(CREAM, 0.8), 4 * k, true)
	_text(big, "SPRINT", sp + Vector2(0, 9 * k), 27 * k, CREAM, 3 * k, 1)

func _paw(c: Vector2, r: float, col: Color) -> void:
	draw_set_transform(c + Vector2(0, r * 0.30), 0.0, Vector2(1.0, 0.82)); draw_circle(Vector2.ZERO, r * 0.62, col, true, -1, true); draw_set_transform(Vector2.ZERO)
	for i in 4: draw_circle(c + Vector2((i - 1.5) * r * 0.52, -r * (0.42 if i in [0, 3] else 0.72)), r * 0.25, col, true, -1, true)

func _heart(c: Vector2, r: float, col: Color, cut := 0.0) -> void:
	var p := PackedVector2Array(); var top := c.y - r + 2.0 * r * cut
	for i in 48:
		var t := i / 48.0 * TAU; var q := c + Vector2(pow(sin(t), 3.0), -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)) / 16.0) * r; q.y = maxf(q.y, top)
		if p.is_empty() or p[p.size() - 1].distance_to(q) > 0.05: p.append(q)
	if p.size() > 5 and cut < 0.95: draw_colored_polygon(p, col)
