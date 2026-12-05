extends Node
## 简短原创占位脚步，实际声音事件由Player/MonsterController产生。
var controller: Node
var _last_x: float = 0
var _distance: float = 0
var _room: String = ""
func configure(owner_controller: Node) -> void:
	controller = owner_controller

func _physics_process(_delta: float) -> void:
	var record: Dictionary = controller.record
	if record.is_empty() or controller.loop.busy or controller.world.transitioning: return
	if _room != record.room:
		_room = record.room
		_distance = 0
		_last_x = record.x
	_distance += absf(float(record.x) - _last_x)
	_last_x = record.x
	if record.room != str(controller.world.current_room.room_id) or record.mode not in ["patrol", "chase", "investigate", "search", "leaving", "emerging"]:
		_distance = 0
		return
	if _distance > 75:
		_distance = 0
		AudioManager.play_cue(&"monster_step", clampf(4.0 - absf(float(record.x) - controller.player.position.x) / 35, -23, 4))
