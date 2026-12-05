extends HotelInteractable

## 五间客房的可躲藏衣柜入口；成败交给怪物控制器。
var controller: Node
func configure(owner_controller: Node, point: Vector2) -> void:
	controller = owner_controller
	position = point
	display_name = "衣柜"
	action_text = "躲藏"
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	var shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(140, 140)
	shape.shape = rectangle
	shape.position.y = -55
	add_child(shape)
	var label := Label.new()
	label.position = Vector2(-80, -142)
	label.size.x = 160
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.text = "衣柜 · E躲藏"
	label.add_theme_font_size_override("font_size", 19)
	add_child(label)

func interact(_interaction: Node) -> bool:
	return controller.enter_wardrobe(self)

func _draw() -> void:
	var room := get_parent().get_parent() if get_parent() != null else null
	if room is HotelRoom and room.background_texture != null:
		return
	var color := Color("8b8366")
	draw_rect(Rect2(-40, -117, 80, 117), Color("403b2e"))
	draw_rect(Rect2(-40, -117, 80, 117), color, false, 3)
	draw_line(Vector2(0, -117), Vector2(0, 0), color, 2)
	draw_circle(Vector2(-8, -58), 3, color)
	draw_circle(Vector2(8, -58), 3, color)
	if controller != null and controller.player.is_hiding:
		draw_rect(Rect2(-4, -112, 8, 108), Color("131b17"))
