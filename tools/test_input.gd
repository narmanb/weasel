extends SceneTree
# Plays the game with pretend fingers and a pretend controller, landscape and portrait:
#   godot --headless --path game -s "$PWD/tools/test_input.gd"
# Exits 1 if anything fails.
const DT := 1.0 / 60.0
var g
var failed := 0

func ok(what: String, passed: bool) -> void:
	print("PASS " if passed else "FAIL ", what)
	if not passed: failed += 1

func touch(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new(); e.index = i; e.position = p; e.pressed = down; g.hud._input(e)

func drag(i: int, p: Vector2, by: Vector2) -> void:
	var e := InputEventScreenDrag.new(); e.index = i; e.position = p; e.relative = by; g.hud._input(e)

func axis(a: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new(); e.device = 0; e.axis = a; e.axis_value = v
	Input.parse_input_event(e); Input.flush_buffered_events()

func button(b: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new(); e.device = 0; e.button_index = b; e.pressed = down
	Input.parse_input_event(e); Input.flush_buffered_events()

func run(frames: int) -> void:
	for i in frames: g._process(DT)

## Runs the game and says how well he went the way `dir` points on screen (1 = exactly).
func heading(dir: Vector2, frames := 40) -> float:
	var from: Vector3 = g.weasel.head_pos(); var yaw: float = g.cam_yaw
	run(frames)
	var moved: Vector3 = g.weasel.head_pos() - from
	var fwd := Vector2(-sin(yaw), -cos(yaw)); var right := Vector2(-fwd.y, fwd.x)
	return Vector2(moved.x, moved.z).normalized().dot(right * dir.x - fwd * dir.y)

func fresh(script: Script) -> void:
	if g: g.queue_free(); await process_frame
	g = load("res://scenes/main.tscn").instantiate()
	if script: g.set_script(script)
	get_root().add_child(g)
	await process_frame; await process_frame
	g.set_process(false)

func _initialize() -> void:
	await process_frame  # the window ignores a size set before the first frame
	var with_pad := GDScript.new()
	with_pad.source_code = "extends \"res://scripts/main.gd\"\nfunc pads() -> Array[int]: return [0]\n"
	with_pad.reload()
	for size: Vector2i in [Vector2i(1600, 900), Vector2i(1080, 2340)]:
		get_root().size = size
		for i in 8: await process_frame
		await fresh(null)
		await fingers(size)
		await fresh(with_pad)
		pad()
	await fresh(null)
	turning()
	g.queue_free(); await process_frame
	print("%d failed" % failed)
	quit(1 if failed else 0)

func fingers(size: Vector2i) -> void:
	var h = g.hud; var s: Vector2 = h.size; var u: float = h.u()
	print("-- touch ", size, ", hud ", s)
	ok("hud fills the screen", s.x > 100 and absf(s.x / s.y - float(size.x) / size.y) < 0.02)
	h._panel.visible = true; await process_frame; h._layout(); await process_frame
	ok("test panel fits", Rect2(Vector2.ZERO, s).grow(1).encloses(h._panel.get_global_rect()))
	h._panel.visible = false
	ok("sprint button fits", Rect2(Vector2.ZERO, s).has_point(h.sprint_pos() + Vector2.ONE * 70 * u))
	var thumb := Vector2(s.x * 0.2, s.y * 0.7)
	touch(0, thumb, true); drag(0, thumb + Vector2(0, -80 * u), Vector2(0, -80)); touch(1, h.sprint_pos(), true)
	ok("stick up runs away from the camera", heading(Vector2.UP) > 0.6)
	ok("sprints while steering", g.weasel.sprint and g.weasel.speed > g.weasel.cruise() * 1.3)
	touch(1, Vector2.ZERO, false); touch(0, thumb, false); run(60)
	ok("letting go stops him", g.weasel.speed < 0.05 and not g.weasel.sprint)
	var yaw: float = g.cam_yaw
	touch(2, Vector2(s.x * 0.75, s.y * 0.4), true); drag(2, Vector2(s.x * 0.7, s.y * 0.4), Vector2(-60, 0)); run(1)
	ok("dragging turns the camera", absf(g.cam_yaw - yaw) > 0.05); touch(2, thumb, false)
	g.set_size_test(1.0); run(150)
	ok("a giant is faster than a lean weasel", g.weasel.cruise() > Weasel.BASE_UNIT * 38.0 * 1.5)

func pad() -> void:
	print("-- controller")
	axis(JOY_AXIS_LEFT_Y, -1.0)
	ok("stick up runs away from the camera", heading(Vector2.UP) > 0.6)
	ok("touch controls hide", g.hud.pad_used)
	for how: String in ["right trigger", "A", "right shoulder"]:
		var press := func(down: bool) -> void:
			if how == "A": button(JOY_BUTTON_A, down)
			elif how == "right shoulder": button(JOY_BUTTON_RIGHT_SHOULDER, down)
			else: axis(JOY_AXIS_TRIGGER_RIGHT, 1.0 if down else 0.0)
		press.call(true); run(30)
		ok(how + " sprints", g.weasel.sprint and g.weasel.speed > g.weasel.cruise() * 1.3)
		press.call(false); run(1)
		ok(how + " let go", not g.weasel.sprint)
	axis(JOY_AXIS_LEFT_Y, 0.0); run(60)
	ok("centred stick stops him", g.weasel.speed < 0.05)
	axis(JOY_AXIS_LEFT_X, 0.12); axis(JOY_AXIS_LEFT_Y, 0.1); run(30)
	ok("stick drift is ignored", g.weasel.speed < 0.05)
	axis(JOY_AXIS_LEFT_X, 0.0); axis(JOY_AXIS_LEFT_Y, 0.0)
	var yaw: float = g.cam_yaw
	axis(JOY_AXIS_RIGHT_X, 1.0); run(20); axis(JOY_AXIS_RIGHT_X, 0.0)
	ok("right stick turns the camera", absf(g.cam_yaw - yaw) > 0.3)
	g.hud.pad_used = false
	button(JOY_BUTTON_DPAD_UP, true)
	ok("d-pad steers", heading(Vector2.UP, 60) > 0.5)
	ok("touch controls hide for the d-pad too", g.hud.pad_used)
	button(JOY_BUTTON_DPAD_UP, false); run(60)
	ok("d-pad let go stops him", g.weasel.speed < 0.05)

## Holding the stick at a snack must always reach it. He once orbited them for ever: too fast to turn that tight.
func turning() -> void:
	print("-- turning onto food")
	var w: Weasel = g.weasel
	for size: float in [0.0, 0.4, 0.7, 1.0, 1.6]:
		for sprint: bool in [false, true]:
			var missed := 0
			for angle: float in [0.8, 1.6, 2.4, 3.1]:
				for away: float in [4.0, 6.0, 9.0]:
					for f: Food in g.foods: f.queue_free()
					g.foods.clear()
					w.stun = 0.0; g.self_wait = 0.0; w.set_size(size, true); w.place(Vector2.ZERO, 0.0)
					w.speed = w.cruise(); w.vel = w.forward() * w.speed
					var snack := Food.make("cheese", 1.0, g.garden); snack.grow = 1.0; g.add_child(snack); g.foods.append(snack)
					var h := w.head_pos()
					snack.position = Vector3(h.x + sin(angle) * away * w.unit, 0, h.z + cos(angle) * away * w.unit)
					for i in 180:
						if not snack in g.foods: break
						var to := snack.position - w.head_pos(); var dir := Vector2(to.x, to.z).normalized()
						var fwd := Vector2(-sin(g.cam_yaw), -cos(g.cam_yaw)); var right := Vector2(-fwd.y, fwd.x)
						g.hud.stick = Vector2(dir.dot(right), -dir.dot(fwd)); g.hud.sprinting = sprint; g.refill = -9.0
						run(1)
					if snack in g.foods: missed += 1
			ok("size %.1f %s reaches every snack (missed %d)" % [size, "sprinting" if sprint else "walking", missed], missed == 0)
