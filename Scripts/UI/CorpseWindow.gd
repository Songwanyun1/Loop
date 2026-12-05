extends VBoxContainer

## 可在Godot场景树中手动调整布局；脚本只填充槽位数据并转发拖放。
@export var slot_scene: PackedScene = preload("res://Scenes/UI/Widgets/CorpseSlot.tscn")
var loop: Node
var window: CanvasLayer
@onready var left_slots: GridContainer = %LeftSlots
@onready var right_slots: GridContainer = %RightSlots
@onready var record_target: Button = %RecordTarget
@onready var record_items: VBoxContainer = %RecordItems
@onready var hint: Label = %Hint
@onready var close_button: Button = %Close

func _ready() -> void:
	record_target.window = window
	close_button.pressed.connect(window.close_window)
	refresh()

func refresh(message: String = "") -> void:
	if not is_node_ready():
		return
	_clear_slots(left_slots)
	_clear_slots(right_slots)
	_clear_slots(record_items)
	for side in range(2):
		var ids: Array = loop.items.inventory.slots if side == 0 else loop.state.corpse.slots
		var container: GridContainer = left_slots if side == 0 else right_slots
		for index in range(4):
			var slot := slot_scene.instantiate()
			slot.window = window
			slot.side = side
			slot.index = index
			var id: StringName = ids[index]
			var item_name: String = "空" if id.is_empty() else loop.items.definition_for(id).display_name
			if not id.is_empty() and loop.items.definition_for(id).two_handed and index == 1:
				item_name += " ↔"
			slot.text = "%s\n%s" % [loop.items.inventory.SLOT_NAMES[index], item_name]
			container.add_child(slot)
	for id in _corpse_record_ids():
		var record := slot_scene.instantiate()
		record.window = window
		record.side = 1
		record.record_id = id
		record.text = "拖动 · " + loop.items.definition_for(id).display_name
		record.custom_minimum_size.y = 42
		record_items.add_child(record)
	hint.text = message if not message.is_empty() else "把物品拖到另一侧；记录拖到左侧记录区。"

func _corpse_record_ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for id in loop.items.instances:
		var item: Dictionary = loop.items.instances[id]
		if item.owner == &"corpse" and item.get("corpse_id", &"") == loop.state.corpse.id and loop.items.catalog.get_definition(item.type_id).record_only:
			result.append(id)
	return result

func _clear_slots(container: Node) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()

func move_dragged_item(data: Dictionary, side: int, index: int, is_record_target: bool) -> void:
	var ok: bool = loop.move_corpse_drag(data, side, index, is_record_target)
	refresh("" if ok else "位置不兼容，物品未移动。")
