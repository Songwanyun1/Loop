extends AudioStreamPlayer

## 原创占位机械铃声；真实房间归属决定可听距离，不负责怪物行为。
var mainline: Node
func configure(controller: Node) -> void:
	mainline = controller
	var sound := AudioManager.cue(&"alarm_ring")
	if sound == null or sound.stream == null: return
	bus = sound.bus
	pitch_scale = sound.pitch
	var wav := sound.stream.duplicate() as AudioStreamWAV
	if wav == null:
		stream = sound.stream
		finished.connect(play)
		return
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = int(wav.get_length() * wav.mix_rate)
	stream = wav

func _physics_process(_delta: float) -> void:
	var gain := -80.0
	for entry in mainline.items.instances.values():
		if entry.type_id != &"alarm" or entry.get("alarm_phase", "idle") != "ringing":
			continue
		if entry.owner in [&"component", &"consumed", &"destroyed", &"evidence"]:
			continue
		var room: StringName = mainline.world.current_room.room_id if entry.owner == &"inventory" else StringName(entry.room_id)
		if room == mainline.world.current_room.room_id:
			gain = maxf(gain, -9.0)
		elif room in [&"room_403", &"room_405"] and mainline.world.current_room.room_id in [&"room_403", &"room_405"]:
			gain = maxf(gain, -20.0)
	var sound := AudioManager.cue(&"alarm_ring")
	volume_db = gain + (sound.volume_db + 9 if sound != null else 0)
	if gain > -70 and stream != null and not playing:
		play()
	elif gain <= -70 and playing:
		stop()
