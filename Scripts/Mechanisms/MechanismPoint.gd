extends HotelInteractable

## 独立机关入口，场景可摆放；操作和状态交给MainlineController。
@export var action_id: StringName
@export var candidate_index: int = -1
var mainline: Node

func setup(controller: Node, action: StringName, caption: String, point: Vector2) -> void:
	mainline = controller
	action_id = action
	display_name = caption
	position = point
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	var shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(140, 120)
	shape.shape = rectangle
	shape.position.y = -50
	add_child(shape)
	var label := Label.new()
	label.position = Vector2(-100, -160 if action == &"search" else -130)
	label.size.x = 200
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.text = caption
	label.add_theme_font_size_override("font_size", 19)
	add_child(label)

func interact(_controller: Node) -> bool:
	return mainline != null and mainline.interact(self)

func _draw() -> void:
	var color := Color("9c9a77")
	var room := get_parent().get_parent() if get_parent() != null else null
	if room != null and room is HotelRoom and room.reference_layout:
		if action_id == &"peek":
			draw_circle(Vector2(0, -71), 8, color, false, 2)
			return
		if action_id == &"search" or action_id == &"cabinet": return
		if action_id in [&"frame_clue", &"tool_rules", &"exit_notice"]:
			draw_rect(Rect2(-25, -160, 50, 36), Color("c8c09e"))
			draw_rect(Rect2(-25, -160, 50, 36), color, false, 3)
			return
	if action_id == &"peek":
		draw_rect(Rect2(-23, -105, 46, 105), Color("5a4937"))
		draw_circle(Vector2(0, -71), 10, color, false, 3)
	elif action_id == &"hole":
		draw_rect(Rect2(-38, -60, 76, 50), color, false, 4)
		draw_rect(Rect2(-30, -52, 60, 34), Color("111817"))
	elif action_id == &"cabinet" or action_id == &"exit":
		draw_rect(Rect2(-42, -105, 84, 105), Color("46534b"))
		draw_rect(Rect2(-42, -105, 84, 105), color, false, 3)
		draw_rect(Rect2(10, -70, 22, 34), Color("252c26"))
		for i in range(3):
			draw_line(Vector2(14, -63 + i * 8), Vector2(28, -63 + i * 8), color, 2)
	else:
		draw_rect(Rect2(-44, -62, 88, 62), Color("5d5540"))
		draw_rect(Rect2(-38, -55, 76, 24), color, false, 2)
		draw_line(Vector2(-13, -43), Vector2(13, -43), color, 3)
