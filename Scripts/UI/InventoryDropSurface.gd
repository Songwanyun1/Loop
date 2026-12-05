extends Control

## 仅场景空白处接收丢弃；分页面板和槽位先接收各自操作。
var window: CanvasLayer

func _can_drop_data(_position: Vector2, data: Variant) -> bool:
	return not window.opened and window.can_manage() and data is Dictionary and data.get("window") == window

func _drop_data(_position: Vector2, data: Variant) -> void:
	window.request_drop(data.source, data.id)
