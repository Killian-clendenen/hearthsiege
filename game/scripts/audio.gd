extends Node
## Sound: pooled 2D/3D one-shots with random variants, crossfading music and ambience loops.

var streams := {}          # name -> AudioStream
var variants := {}         # prefix -> Array[String]
var pool3d: Array[AudioStreamPlayer3D] = []
var pool2d: Array[AudioStreamPlayer] = []
var music_a: AudioStreamPlayer
var music_b: AudioStreamPlayer
var music_cur := ""
var amb := {}              # name -> AudioStreamPlayer
var amb_target := {}       # name -> linear volume 0..1

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b in ["Music", "SFX", "Ambience"]:
		if AudioServer.get_bus_index(b) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	var rv := AudioEffectReverb.new()
	rv.room_size = 0.35
	rv.wet = 0.08
	AudioServer.add_bus_effect(AudioServer.get_bus_index("SFX"), rv)
	_scan("res://assets/sfx")
	_scan("res://assets/music")
	for i in 24:
		var p := AudioStreamPlayer3D.new()
		p.bus = "SFX"
		p.unit_size = 9.0
		p.max_distance = 70.0
		p.attenuation_filter_cutoff_hz = 9000
		add_child(p)
		pool3d.append(p)
	for i in 10:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		pool2d.append(p)
	music_a = AudioStreamPlayer.new()
	music_b = AudioStreamPlayer.new()
	for m in [music_a, music_b]:
		m.bus = "Music"
		m.volume_db = -80
		add_child(m)
	apply_volumes()

func _list(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	if ResourceLoader.has_method("list_directory"):
		for f in ResourceLoader.list_directory(dir):
			out.append(f)
	else:
		for f in DirAccess.get_files_at(dir):
			out.append(f.trim_suffix(".import").trim_suffix(".remap"))
	return out

func _scan(dir: String) -> void:
	for f in _list(dir):
		if not f.ends_with(".ogg"):
			continue
		var n := f.get_basename()
		var s = load(dir + "/" + f)
		if s == null:
			continue
		streams[n] = s
		# "swing_3" -> variant group "swing"
		var parts := n.rsplit("_", true, 1)
		if parts.size() == 2 and parts[1].is_valid_int():
			if not variants.has(parts[0]):
				variants[parts[0]] = []
			variants[parts[0]].append(n)

func apply_volumes() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(max(Game.master_volume, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(max(Game.music_volume, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), linear_to_db(max(Game.sfx_volume, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Ambience"), linear_to_db(max(Game.sfx_volume * 0.9, 0.0001)))

func _pick(name: String) -> AudioStream:
	if variants.has(name):
		var arr: Array = variants[name]
		return streams[arr[randi() % arr.size()]]
	return streams.get(name)

func play(name: String, vol_db: float = 0.0, pitch_var: float = 0.06) -> void:
	var s := _pick(name)
	if s == null:
		return
	for p in pool2d:
		if not p.playing:
			p.stream = s
			p.volume_db = vol_db
			p.pitch_scale = randf_range(1.0 - pitch_var, 1.0 + pitch_var)
			p.play()
			return

var last_at := ""   # v0.13.1: the last positional sound (tests check family voices)

func play_at(name: String, pos: Vector3, vol_db: float = 0.0, pitch_var: float = 0.08, pitch: float = 1.0) -> void:
	var s := _pick(name)
	last_at = name
	if s == null:
		return
	var best: AudioStreamPlayer3D = null
	for p in pool3d:
		if not p.playing:
			best = p
			break
	if best == null:
		best = pool3d[randi() % pool3d.size()]
	best.stream = s
	best.global_position = pos
	best.volume_db = vol_db
	best.pitch_scale = pitch * randf_range(1.0 - pitch_var, 1.0 + pitch_var)
	best.play()

## Crossfade to a music track ("" = silence).
func set_music(track: String, fade: float = 2.5) -> void:
	if track == music_cur:
		return
	music_cur = track
	var old := music_a if music_a.playing and music_a.volume_db > -60 else music_b
	var nw := music_b if old == music_a else music_a
	var tw := create_tween().set_parallel(true)
	if old.playing:
		tw.tween_property(old, "volume_db", -80.0, fade)
	if track != "" and streams.has(track):
		var st: AudioStream = streams[track]
		if st is AudioStreamOggVorbis:
			(st as AudioStreamOggVorbis).loop = true
		nw.stream = st
		nw.volume_db = -40
		nw.play()
		tw.tween_property(nw, "volume_db", -6.0 if track != "battle" and track != "boss" else -4.0, fade)

## Target linear volumes for named ambience loops (amb_birds, amb_wind, ...).
func set_ambience(targets: Dictionary) -> void:
	for k in targets:
		if not amb.has(k):
			if not streams.has(k):
				continue
			var p := AudioStreamPlayer.new()
			p.bus = "Ambience"
			var st: AudioStream = streams[k]
			if st is AudioStreamOggVorbis:
				(st as AudioStreamOggVorbis).loop = true
			p.stream = st
			p.volume_db = -60
			add_child(p)
			p.play()
			amb[k] = p
		amb_target[k] = targets[k]
	for k in amb:
		if not targets.has(k):
			amb_target[k] = 0.0

func stop_all() -> void:
	set_music("")
	for k in amb:
		amb_target[k] = 0.0

func _process(delta: float) -> void:
	for k in amb:
		var p: AudioStreamPlayer = amb[k]
		var cur := db_to_linear(p.volume_db)
		var tgt: float = amb_target.get(k, 0.0)
		cur = move_toward(cur, tgt, delta * 0.4)
		p.volume_db = linear_to_db(max(cur, 0.0001))
