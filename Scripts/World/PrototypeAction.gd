extends HotelInteractable
## 原型的房门、楼梯、观察、诱饵、电闸和出口。

@export_enum("portal", "observe", "radio", "switch", "exit") var action: String = "portal"
@export var target_position: Vector2
@export var target_bounds: Rect2
@export var target_zone: StringName
@export var target_title: String

func get_prompt(_player: Node) -> String:
	if action == "portal":
		return "[E] %s%s" % [prompt, "（已打开）" if GameState.get_flag(persistent_id) else ""]
	if action == "switch":
		return "电闸已关闭 · 下方通路已安全" if GameState.get_flag(&"power_off") else "[E] 关闭走廊电闸，让怪物退入黑暗"
	if action == "radio":
		return "[E] 开启收音机 · 将怪物引向左侧（8 秒）"
	if action == "exit":
		return "[按住 E] 用撬棍打开出口（3 秒）"
	return "[E] 观察门外的动静"

func can_interact(player: Node) -> bool:
	return not player.input_locked

func interact(player: Node) -> void:
	if not can_interact(player):
		return
	var game: Node = player.game
	match action:
		"portal":
			GameState.set_flag(persistent_id, true)
			game.travel_to(target_position, target_bounds, target_zone, target_title)
		"observe":
			game.observe_corridor()
		"radio":
			game.distract_monster(global_position)
		"switch":
			GameState.set_flag(&"power_off", true)
			game.get_node("Monster").hide()
			game.notify("电闸落下，怪物退入黑暗。这个改变会保留。现在可以带撬棍去二楼。")
		"exit":
			game.try_exit()
