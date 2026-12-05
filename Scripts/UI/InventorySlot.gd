extends Button

## UI 只携带拖拽请求；取消或无效落点不提前移除物品。
var compact: bool = false
var index: int
var window: CanvasLayer

func _get_drag_data(_position: Vector2) -> Variant:
	var id: StringName = window.items.inventory.slots[index]
	if not window.can_manage() or id.is_empty():
		return null
	window.select_slot(index)
	window.begin_drag()
	var preview := Label.new()
	preview.text = window.items.definition_for(id).display_name
	preview.add_theme_font_size_override("font_size", 23)
	set_drag_preview(preview)
	return {"window": window, "source": index, "id": id}

func _can_drop_data(_position: Vector2, data: Variant) -> bool:
	return window.can_manage() and data is Dictionary and data.get("window") == window

func _drop_data(_position: Vector2, data: Variant) -> void:
	window.request_move(data.source, index, data.id)

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and window != null:
		window.end_drag()
