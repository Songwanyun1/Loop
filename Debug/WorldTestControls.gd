extends Node

## 验收入口：F7切换附近通行状态，K测试死亡。F8由编辑器用于停止运行，不能占用。
@export var enabled: bool = false

func _unhandled_key_input(event: InputEvent) -> void:
	if not enabled or not OS.is_debug_build():
		return
	if OS.is_debug_build() and event.is_action_pressed("debug_die") and not event.is_echo():
		var loop := get_parent().get_node_or_null("LoopController")
		if loop != null and not get_tree().paused:
			loop.request_death(&"debug")
			get_viewport().set_input_as_handled()
		return
	if not event.is_action_pressed("debug_toggle_passage") or event.is_echo():
		return
	var world: Node = get_parent().get_node("WorldController")
	var passage := get_parent().get_node("InteractionController").current_target as HotelPassage
	if not world.transitioning and passage != null:
		GameState.set_passage_state(passage.passage_id, 1 if passage.current_state == 0 else 0)
		get_viewport().set_input_as_handled()
