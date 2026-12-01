extends Node

## 系统 2 验收入口：F7 切换附近门的锁定/楼梯的损毁状态。正式使用时移除此节点。
func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_action_pressed("debug_toggle_passage") or event.is_echo():
		return
	var world: Node = get_parent().get_node("WorldController")
	var passage: HotelPassage = world.current_passage
	if not world.transitioning and passage != null:
		GameState.set_passage_state(passage.passage_id, 1 if passage.current_state == 0 else 0)
		get_viewport().set_input_as_handled()
