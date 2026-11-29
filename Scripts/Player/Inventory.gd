extends Node

signal inventory_changed
enum Slot { LEFT_HAND, RIGHT_HAND, POCKET_A, POCKET_B }
var slots: Array[StringName] = [&"", &"", &"", &""]

func add_item(item_id: StringName) -> bool:
	if item_id == &"crowbar_01":
		if slots[0] != &"" or slots[1] != &"":
			return false
		slots[0] = item_id
		slots[1] = item_id
	else:
		var index := slots.find(&"")
		if index == -1:
			return false
		slots[index] = item_id
	GameState.item_locations[item_id] = "player"
	inventory_changed.emit()
	return true

func has_item(item_id: StringName) -> bool:
	return slots.has(item_id)

func unique_items() -> Array[StringName]:
	var result: Array[StringName] = []
	for item_id in slots:
		if item_id != &"" and not result.has(item_id):
			result.append(item_id)
	return result

func remove_item(item_id: StringName) -> void:
	for index in range(slots.size()):
		if slots[index] == item_id:
			slots[index] = &""
	inventory_changed.emit()

func clear() -> void:
	slots.assign([&"", &"", &"", &""])
	inventory_changed.emit()
