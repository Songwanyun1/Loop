extends Node

## 只消费既有事件，不发出AI声源，不修改玩法。
var main: Node
var items: Node
var player: Node
var world: Node
var loop: Node
var _injury: int
var _radios: Array[StringName] = []

func configure(root: Node) -> void:
	main = root
	items = main.get_node("ItemWorldController")
	player = main.get_node("Player")
	world = main.get_node("WorldController")
	loop = main.get_node("LoopController")
	_injury = player.injury_level
	player.footstep.connect(func(_position, running): AudioManager.play_cue(&"footstep", 0, 1.15 if running else 0.9))
	player.injury_changed.connect(func(level):
		if level > _injury: AudioManager.play_cue(&"hurt")
		elif level < _injury and not loop.busy: AudioManager.play_cue(&"heal")
		_injury = level)
	items.picked_up.connect(func(_id): AudioManager.play_cue(&"pickup"))
	world.travel_finished.connect(func(): AudioManager.play_cue(&"door"))
	world.travel_failed.connect(func(_reason): AudioManager.play_cue(&"error"))
	items.noise_emitted.connect(_noise)
	main.get_node("ItemUseController").effect_requested.connect(_effect)
	loop.death_started.connect(func(_cause): AudioManager.stop_world_sounds(); AudioManager.play_cue(&"death"))
	loop.loop_started.connect(func(_number): AudioManager.play_cue(&"rebirth"); _start_background())
	loop.game_restored.connect(func(): AudioManager.stop_world_sounds(); _radios.clear(); _start_background())
	if main.has_node("MonsterController"):
		main.get_node("MonsterController").attack_started.connect(func(_fatal): AudioManager.play_cue(&"grab"))
		main.get_node("MonsterController").repelled.connect(func(_type): AudioManager.play_cue(&"repel"))
	_start_background()

func _start_background() -> void:
	if AudioManager.library == null: return
	AudioManager.start_loop(&"background", AudioManager.library.ambience)
	AudioManager.start_loop(&"music", AudioManager.library.music)

func _noise(room: StringName, _position: Vector2, _strength: float, kind: StringName) -> void:
	if room != world.current_room.room_id: return
	if kind in [&"drop", &"glass_break"]:
		AudioManager.play_cue(kind)

func _effect(kind: StringName, _context: Dictionary) -> void:
	if kind != &"radio": AudioManager.play_cue(kind)

func _process(_delta: float) -> void:
	if loop == null: return
	var active: Array[StringName] = []
	for id in items.instances:
		var record: Dictionary = items.instances[id]
		if record.type_id != &"radio" or float(record.get("remaining", 0)) <= 0: continue
		if record.owner == &"inventory" or (record.owner == &"world" and record.room_id == world.current_room.room_id):
			active.append(id)
			AudioManager.start_loop(StringName("radio_" + str(id)), &"radio")
	for id in _radios:
		if not active.has(id): AudioManager.stop_loop(StringName("radio_" + str(id)))
	_radios = active

func _exit_tree() -> void:
	AudioManager.stop_world_sounds()
