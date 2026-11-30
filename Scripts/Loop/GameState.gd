extends Node
## 跨循环保留的数据。不要在这里存场景节点引用。

signal world_flag_changed(flag_id: StringName, value: Variant)

var loop_count: int = 1
var flags: Dictionary = {}
var item_locations: Dictionary = {}
var corpse_data: Dictionary = {}
var memories: Array[StringName] = []


func set_flag(flag_id: StringName, value: Variant) -> void:
	flags[flag_id] = value
	world_flag_changed.emit(flag_id, value)


func get_flag(flag_id: StringName, default_value: Variant = false) -> Variant:
	return flags.get(flag_id, default_value)


func reset_run() -> void:
	loop_count = 1
	flags.clear()
	item_locations.clear()
	corpse_data.clear()
	memories.clear()
