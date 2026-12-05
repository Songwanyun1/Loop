extends Node

signal volume_changed(category: StringName, value: float)
@export var library: HotelAudioLibrary = preload("res://Data/Audio/Default.tres")
@export var settings_path: String = "user://settings.cfg"
var volumes: Dictionary = {&"master": 0.8, &"ambience": 0.6, &"sfx": 0.8}
const BUSES = {&"master": "Master", &"ambience": "Ambience", &"sfx": "SFX"}
var _voices: Array[AudioStreamPlayer] = []
var _loops: Dictionary = {}
var _last_play: Dictionary = {}
var last_error: String = ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in ["Ambience", "Music", "SFX", "UI"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
		AudioServer.set_bus_send(AudioServer.get_bus_index(bus), "Ambience" if bus == "Music" else ("SFX" if bus == "UI" else "Master"))
	load_settings()
	get_tree().node_added.connect(_connect_button)

func _connect_button(node: Node) -> void:
	if node is BaseButton:
		node.pressed.connect(func(): play_cue(&"ui_click"))

func load_settings() -> void:
	var config := ConfigFile.new()
	config.load(settings_path)
	for category in volumes:
		var value = config.get_value("audio", str(category), volumes[category])
		if (value is float or value is int) and is_finite(float(value)):
			volumes[category] = clampf(float(value), 0, 1)
		_apply(category)

func save_settings() -> bool:
	var config := ConfigFile.new()
	for category in volumes:
		config.set_value("audio", str(category), volumes[category])
	var error := config.save(settings_path)
	last_error = "" if error == OK else "设置保存失败：" + error_string(error)
	return error == OK

func set_volume(category: StringName, value: float) -> void:
	if not volumes.has(category) or not is_finite(value):
		return
	volumes[category] = clampf(value, 0, 1)
	_apply(category)
	volume_changed.emit(category, volumes[category])

func _apply(category: StringName) -> void:
	var index := AudioServer.get_bus_index(BUSES[category])
	var value: float = volumes[category]
	AudioServer.set_bus_mute(index, value <= 0)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(0.0001, value)))

func cue(id: StringName) -> HotelAudioCue:
	return library.find(id) if library != null else null

func play_cue(id: StringName, gain_db: float = 0, pitch_scale: float = 1) -> AudioStreamPlayer:
	var sound := cue(id)
	if sound == null or sound.stream == null:
		return null
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last_play.get(id, -100.0)) < sound.cooldown:
		return null
	_last_play[id] = now
	var voice: AudioStreamPlayer
	for candidate in _voices:
		if not candidate.playing:
			voice = candidate
			break
	if voice == null:
		if _voices.size() >= library.max_voices:
			voice = _voices.pop_front()
			_voices.append(voice)
			voice.stop()
		else:
			voice = AudioStreamPlayer.new()
			add_child(voice)
			_voices.append(voice)
	voice.process_mode = Node.PROCESS_MODE_ALWAYS if sound.bus == "UI" else Node.PROCESS_MODE_PAUSABLE
	voice.stream = sound.stream
	voice.bus = sound.bus
	voice.volume_db = sound.volume_db + gain_db
	voice.pitch_scale = clampf(sound.pitch * pitch_scale, 0.1, 4)
	voice.play()
	return voice

func start_loop(key: StringName, id: StringName) -> AudioStreamPlayer:
	if _loops.has(key):
		return _loops[key]
	var sound := cue(id)
	if sound == null or sound.stream == null:
		return null
	var voice := AudioStreamPlayer.new()
	voice.process_mode = Node.PROCESS_MODE_PAUSABLE
	voice.stream = sound.stream.duplicate()
	if voice.stream is AudioStreamWAV:
		voice.stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		voice.stream.loop_begin = 0
		voice.stream.loop_end = int(voice.stream.get_length() * voice.stream.mix_rate)
	voice.bus = sound.bus
	voice.volume_db = sound.volume_db
	voice.pitch_scale = sound.pitch
	voice.finished.connect(voice.play)
	add_child(voice)
	_loops[key] = voice
	voice.play()
	return voice

func stop_loop(key: StringName) -> void:
	if _loops.has(key):
		var voice: AudioStreamPlayer = _loops[key]
		voice.stop()
		voice.queue_free()
		_loops.erase(key)

func stop_world_sounds() -> void:
	for voice in _voices:
		if voice.process_mode != Node.PROCESS_MODE_ALWAYS:
			voice.stop()
	for key in _loops.keys():
		stop_loop(key)
