extends Button

## 图形照片碎片：同一实体的正倒两种展示，槽位拖放不复制实物。
var window: CanvasLayer
var piece: int = -1
var inverted: bool = false
var slot: int = -1
var texture: Texture2D

func setup(owner_window: CanvasLayer, index: int, flip: bool, slot_index: int = -1) -> void:
	window = owner_window
	piece = index
	inverted = flip
	slot = slot_index
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(140, 210) if slot >= 0 else Vector2(78, 117)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pressed.connect(func():
		if slot >= 0:
			window.place_selected(slot)
		else:
			window.select_fragment(piece, inverted))
	texture = window.mainline.definition.photo_images[piece] if piece >= 0 else null
	queue_redraw()

func _draw() -> void:
	var bounds := Rect2(Vector2.ZERO, size)
	draw_rect(bounds, Color("171e1b"))
	draw_rect(bounds.grow(-1), Color("b5ad89"), false, 2)
	if texture == null:
		draw_line(Vector2(20, size.y / 2), Vector2(size.x - 20, size.y / 2), Color("5b6857"), 2)
		return
	var inset := Vector2(5, 5)
	var draw_size := size - inset * 2
	draw_set_transform(size / 2, PI if inverted else 0)
	draw_texture_rect(texture, Rect2(-draw_size / 2, draw_size), false, Color(1, 1, 1, 0.3) if disabled and slot < 0 else Color.WHITE)
	draw_set_transform(Vector2.ZERO)
	if slot < 0 and window.selected_piece == piece and window.selected_inverted == inverted:
		draw_rect(bounds.grow(-3), Color("e1c77d"), false, 4)

func _get_drag_data(_position: Vector2) -> Variant:
	if slot >= 0 or disabled:
		return null
	window.select_fragment(piece, inverted)
	var preview := TextureRect.new()
	preview.texture = texture
	preview.custom_minimum_size = Vector2(70, 105)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	set_drag_preview(preview)
	return {"kind": "photo_fragment", "piece": piece, "inverted": inverted}

func _can_drop_data(_position: Vector2, data: Variant) -> bool:
	return slot >= 0 and data is Dictionary and data.get("kind") == "photo_fragment" and data.get("piece") is int and data.get("inverted") is bool

func _drop_data(_position: Vector2, data: Variant) -> void:
	if _can_drop_data(_position, data):
		window.selected_piece = data.piece
		window.selected_inverted = data.inverted
		window.place_selected(slot)
