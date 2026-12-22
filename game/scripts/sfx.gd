class_name Sfx
extends Node
## Sound by file name. Any mp3 / ogg / wav dropped into assets/sfx or assets/voice under the same name wins.

static var me: Sfx
var bank := {}
var pool: Array[AudioStreamPlayer] = []
var at := 0
var volume := 1.0

func _ready() -> void:
	me = self
	if AudioServer.get_bus_effect_count(0) == 0:   # a big moment stacks many sounds: keep phone speakers from crackling
		var limit := AudioEffectHardLimiter.new(); limit.ceiling_db = -1.0; AudioServer.add_bus_effect(0, limit)
	for dir in ["res://assets/sfx/", "res://assets/voice/"]:
		if not DirAccess.dir_exists_absolute(dir): continue
		for f in ResourceLoader.list_directory(dir):
			if f.get_extension() in ["wav", "ogg", "mp3"]: bank[f.get_basename()] = load(dir + f)
	for i in 14: var p := AudioStreamPlayer.new(); add_child(p); pool.append(p)
	if bank.has("ambience"):
		var a := AudioStreamPlayer.new(); var s: AudioStream = bank["ambience"]
		if s is AudioStreamWAV: s.loop_mode = AudioStreamWAV.LOOP_FORWARD; s.loop_end = int(s.get_length() * s.mix_rate)
		a.stream = s; a.volume_db = -12.0; add_child(a); a.play()

static func play(n: String, db := 0.0, pitch := 1.0) -> void:
	if me == null or not me.bank.has(n): return
	var p := me.pool[me.at]; me.at = (me.at + 1) % me.pool.size()
	p.stream = me.bank[n]; p.volume_db = db; p.pitch_scale = clampf(pitch * randf_range(0.95, 1.05), 0.2, 3.0); p.play()

static func any(prefix: String, count: int, db := 0.0, pitch := 1.0) -> void: play(prefix + str(randi_range(1, count)), db, pitch)

static func play_at(n: String, pos: Vector3, db := 0.0, pitch := 1.0) -> void:
	if me == null: return
	var c := me.get_viewport().get_camera_3d()
	play(n, db - (clampf(c.global_position.distance_to(pos) * 0.5, 0.0, 24.0) if c else 0.0), pitch)
