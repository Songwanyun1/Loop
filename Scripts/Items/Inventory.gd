extends Node
signal inventory_changed
enum Slot { LEFT_HAND, RIGHT_HAND, POCKET_A, POCKET_B }
var slots: Array[StringName] = [&"", &"", &"", &""]

func layout_with_item(layout: Array[StringName], item_id: StringName) -> Array[StringName]:
	if layout.has(item_id) or HotelItemCatalog.definition(item_id) == null:
		return []
	var result: Array[StringName] = layout.duplicate()
	if HotelItemCatalog.is_large(item_id):
		if result[0] != &"" or result[1] != &"":
			return []
		result[0] = item_id
		result[1] = item_id
	else:
		# 小件优先放入口袋，保留双手搬运大件。
		var placed := false
		for index in [2, 3, 0, 1]:
			if result[index] == &"":
				result[index] = item_id
				placed = true
				break
		if not placed:
			return []
	return result

func add_item(item_id: StringName) -> bool:
	var next := layout_with_item(slots, item_id)
	if next.is_empty():
		return false
	slots = next
	GameState.item_locations[item_id] = {"owner": "player"}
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
	for index in range(4):
		if slots[index] == item_id:
			slots[index] = &""
	inventory_changed.emit()

func move_slot(source: int, destination: int) -> bool:
	if source < 0 or source > 3 or destination < 0 or destination > 3:
		return false
	if source == destination:
		return true
	var item_id: StringName = slots[source]
	var other: StringName = slots[destination]
	if item_id == &"":
		return false
	if HotelItemCatalog.is_large(item_id) or HotelItemCatalog.is_large(other):
		return false
	slots[source] = other
	slots[destination] = item_id
	inventory_changed.emit()
	return true

func clear() -> void:
	slots.assign([&"", &"", &"", &""])
	inventory_changed.emit()
