@tool
extends Node2D
## 可在编辑器逐个移动/替换的家具占位；不把参考截图当整景贴图。
@export_enum("bed", "nightstand", "window", "tv", "wardrobe", "desk", "mirror", "shelf", "cabinet", "low_table", "high_table", "chair", "cleaning", "cloth", "picture", "calendar", "clock", "elevator", "phone") var kind: String = "bed":
	set(value): kind = value; queue_redraw()
@export var prop_size: Vector2 = Vector2(180, 100):
	set(value): prop_size = value; queue_redraw()
@export var caption: String = "":
	set(value): caption = value; queue_redraw()
@export_group("素材与关联布局")
@export var texture: Texture2D:
	set(value): texture = value; queue_redraw()
## 关联的物品节点、LayoutPoints标记；通过旅馆布局工作台同步，支持撤销。
@export var linked_nodes: Array[NodePath] = []

func _get_rect() -> Rect2:
	return Rect2(-prop_size.x / 2, -prop_size.y, prop_size.x, prop_size.y)

func _ready() -> void:
	# 排在同房物品/机关之前绘制，但仍在Room背景之后。
	if not Engine.is_editor_hint():
		get_parent().move_child.call_deferred(self, 0)
func _draw() -> void:
	if texture != null:
		draw_texture_rect(texture, _get_rect(), false)
		return
	var w := prop_size.x
	var h := prop_size.y
	var wood := Color("65523c")
	var edge := Color("a29573")
	var dark := Color("282f2b")
	var r := Rect2(-w / 2, -h, w, h)
	match kind:
		"window":
			draw_rect(r, dark)
			draw_rect(r, edge, false, 4)
			for i in range(5): draw_rect(Rect2(-w / 2 + 6, -h + 8 + i * (h - 16) / 5, w - 12, 15), wood)
			draw_rect(Rect2(-w / 2 - 12, -h, 32, h), Color("795c56"))
			draw_rect(Rect2(w / 2 - 20, -h, 32, h), Color("795c56"))
		"bed":
			draw_rect(Rect2(-w / 2, -h + 24, w, h - 36), Color("816a5d"))
			for x in range(int(-w / 2 + 8), int(w / 2 - 5), 24):
				for y in range(int(-h + 35), -10, 20): draw_circle(Vector2(x, y), 2, edge)
			draw_rect(Rect2(-w / 2, -h, 10, h), wood)
			draw_rect(Rect2(w / 2 - 10, -h + 15, 10, h - 15), wood)
		"nightstand", "cabinet", "wardrobe", "shelf":
			draw_rect(r, wood if kind != "cabinet" else Color("58625b"))
			draw_rect(r.grow(-5), edge, false, 2)
			if kind == "shelf":
				for y in range(int(-h + 15), -10, 32):
					draw_line(Vector2(-w / 2 + 5, y + 22), Vector2(w / 2 - 5, y + 22), edge, 2)
					for x in range(int(-w / 2 + 10), int(w / 2 - 5), 17): draw_rect(Rect2(x, y, 9, 20), Color("8e967e"))
			else:
				draw_line(Vector2(0, -h + 5), Vector2(0, -5), edge, 2)
				draw_circle(Vector2(-7, -h / 2), 3, edge)
				draw_circle(Vector2(7, -h / 2), 3, edge)
		"desk", "low_table", "high_table":
			draw_rect(Rect2(-w / 2, -h, w, 12), wood)
			draw_rect(Rect2(-w / 2 + 7, -h, 9, h), wood)
			draw_rect(Rect2(w / 2 - 16, -h, 9, h), wood)
			if kind == "desk": draw_rect(Rect2(w / 2 - 54, -h + 12, 42, h - 18), wood)
		"tv":
			draw_rect(r, Color("3c4945"))
			draw_rect(Rect2(-w / 2 + 8, -h + 8, w - 28, h - 17), Color("182622"))
			draw_rect(r.grow(-2), edge, false, 2)
		"mirror", "picture", "calendar":
			draw_rect(r, wood)
			draw_rect(r.grow(-5), Color("54625f") if kind == "mirror" else Color("b6ad8d"))
			if kind == "calendar":
				for y in range(int(-h + 20), -10, 12):
					for x in range(int(-w / 2 + 10), int(w / 2 - 8), 12): draw_rect(Rect2(x, y, 4, 4), wood)
		"chair":
			draw_rect(Rect2(-w / 2, -h, 9, h), wood)
			draw_rect(Rect2(-w / 2, -h, w, h * 0.45), wood)
			draw_rect(Rect2(-w / 2, -h * 0.45, w, 10), wood)
			draw_rect(Rect2(w / 2 - 8, -h * 0.45, 8, h * 0.45), wood)
		"cleaning":
			draw_line(Vector2(-w / 4, -h), Vector2(-w / 4, -10), edge, 5)
			draw_rect(Rect2(-w / 4 - 12, -15, 26, 15), wood)
			draw_rect(Rect2(10, -28, 32, 28), Color("687469"))
		"cloth": draw_rect(Rect2(-w / 2, -h, w, h), Color("b8b097"))
		"clock":
			draw_circle(Vector2(0, -h / 2), h / 2, Color("c8bd99"))
			draw_arc(Vector2(0, -h / 2), h / 2, 0, TAU, 32, wood, 4, true)
			draw_line(Vector2(0, -h / 2), Vector2(0, -h + 8), wood, 3)
			draw_line(Vector2(0, -h / 2), Vector2(12, -h / 2 + 7), wood, 3)
		"phone":
			draw_rect(r, Color("b4ad8e"))
			draw_line(Vector2(-w / 2 + 5, -h - 5), Vector2(w / 2 - 5, -h - 5), edge, 8)
			for i in range(3): draw_circle(Vector2(-8 + i * 9, -h / 2), 2, dark)
		"elevator":
			draw_rect(r, Color("343d38"))
			draw_rect(r, edge, false, 5)
			draw_line(Vector2(0, -h), Vector2(0, 0), edge, 2)
			draw_rect(Rect2(-25, -h - 18, 50, 10), Color("d79a49"))
	if not caption.is_empty(): draw_string(ThemeDB.fallback_font, Vector2(-w / 2, -h - 12), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, edge)
