extends HotelInteractable

## 系统8：尸体表现只对应GameState的唯一记录，物品转移由Loop/Items验证。
var loop: Node

func _ready() -> void:
	super._ready()
	display_name = "上一轮的尸体"
	action_text = "查看"
	collision_layer = 0
	collision_mask = 2
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(150, 120)
	shape.shape = rect
	shape.position.y = -30
	add_child(shape)
	var label := Label.new()
	label.text = "上一轮的自己"
	label.position = Vector2(-66, -72)
	label.add_theme_font_size_override("font_size", 18)
	add_child(label)
	queue_redraw()

func _draw() -> void:
	draw_circle(Vector2(-24, -14), 13, Color("a69e91"))
	draw_line(Vector2(-8, -12), Vector2(35, -12), Color("777c78"), 18, true)
	draw_line(Vector2(25, -12), Vector2(55, -3), Color("777c78"), 9, true)

func interact(_controller: Node) -> bool:
	return loop != null and loop.window.open_corpse()
