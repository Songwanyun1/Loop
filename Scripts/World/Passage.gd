@tool
class_name HotelPassage
extends HotelInteractable

## 系统 2｜通行入口配置，继承统一交互契约；World 执行最终通行验证与切换。
@export var passage_id: StringName
@export var target_room_id: StringName
@export var target_spawn_id: StringName

var current_state: int = 0


func _init() -> void:
	action_text = "进入"


func _ready() -> void:
	super()
	refresh_visual()


func interact(controller: Node) -> bool:
	return controller.request_travel(self)


func get_kind() -> StringName:
	return &"passage"


func get_default_state() -> int:
	return 0


func can_travel() -> bool:
	return current_state == 0


func get_blocked_reason() -> String:
	return "无法通行"


func get_prompt() -> String:
	if not can_travel():
		return "%s：%s" % [display_name, get_blocked_reason()]
	return "按 E %s · %s" % [action_text, display_name]


func apply_world_state(game_state: Node) -> void:
	game_state.register_passage(passage_id, get_kind(), get_default_state())
	current_state = game_state.get_passage_state(passage_id, get_default_state())
	refresh_visual()


func refresh_visual() -> void:
	if has_node("Label"):
		$Label.text = display_name
	queue_redraw()


func _draw() -> void:
	var room := get_parent().get_parent() if get_parent() != null else null
	if room is HotelRoom and room.background_texture != null:
		return # 门已包含在整景图中；交互选中圆环仍由基类绘制。
	var tint := Color(0.3, 0.7, 0.65) if can_travel() else Color(0.7, 0.35, 0.3)
	if get_kind() == &"stairs":
		for step in range(5):
			draw_rect(Rect2(-50 + step * 20, -20 - step * 20, 20, 20 + step * 20), tint)
	else:
		draw_rect(Rect2(-36, -112, 72, 112), tint.darkened(0.6))
		draw_rect(Rect2(-36, -112, 72, 112), tint, false, 3.0)
		draw_circle(Vector2(23, -50), 4, tint)
	if not can_travel():
		draw_line(Vector2(-40, -100), Vector2(40, -15), tint, 5.0)
