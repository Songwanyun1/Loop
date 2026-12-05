extends Button

## 尸体窗口的拖放槽位；不在拖动开始时改变归属，放置时由Loop一次性验证提交。
var window: CanvasLayer
@export var side: int = 0
@export var index: int = 0
var record_id: StringName = &""
@export var record_target: bool = false

func _get_drag_data(_position: Vector2) -> Variant:
	if record_target or not window.loop.can_manage_corpse():
		return null
	var id: StringName = record_id if not record_id.is_empty() else _slot_id()
	if id.is_empty():
		return null
	var preview := Label.new()
	preview.text = window.loop.items.definition_for(id).display_name
	preview.add_theme_font_size_override("font_size", 22)
	set_drag_preview(preview)
	return {"window": window, "side": side, "index": index, "record_id": record_id, "id": id}

func _can_drop_data(_position: Vector2, data: Variant) -> bool:
	return window.loop.can_manage_corpse() and data is Dictionary and data.get("window") == window

func _drop_data(_position: Vector2, data: Variant) -> void:
	var target_record := not record_id.is_empty()
	window.move_dragged_item(data, side, index, record_target)

func _slot_id() -> StringName:
	var values: Array = window.loop.items.inventory.slots if side == 0 else window.loop.state.corpse.slots
	return values[index]
