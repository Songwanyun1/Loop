extends Node

## 系统 4：容量与占手规则。双手同 ID 表示同一实例；验证先于提交。
signal changed
signal equipment_changed(id: StringName, previous_slots: Array, current_slots: Array)
const SLOT_NAMES = ["左口袋", "左手", "右手", "右口袋"]
var slots: Array[StringName] = [&"", &"", &"", &""]
var _items: Node
var active_id: StringName

func configure(items: Node) -> void:
	_items = items

func find_slot(id: StringName) -> int:
	return slots.find(id) if not id.is_empty() else -1

func placement_error(id: StringName) -> String:
	var definition: HotelItemDefinition = _items.definition_for(id)
	if definition == null:
		return "物品数据无效"
	if not definition.portable or definition.record_only or definition.evidence:
		return "此物品不进入四格背包"
	if definition.two_handed:
		if _items.player.injury_level >= 2:
			return "重伤时不能拿双手物品"
		return "" if slots[1].is_empty() and slots[2].is_empty() else "请先腾空双手"
	for index in range(4):
		if slots[index].is_empty() and (index != 2 or _items.player.injury_level < 2):
			return ""
	return "背包已满"

func insert(id: StringName) -> bool:
	if find_slot(id) >= 0 or not placement_error(id).is_empty():
		return false
	if _items.definition_for(id).two_handed:
		slots[1] = id
		slots[2] = id
	else:
		for index in [0, 3, 1, 2]:
			if index == 2 and _items.player.injury_level >= 2:
				continue
			if slots[index].is_empty():
				slots[index] = id
				break
	equipment_changed.emit(id, [], occupied_slots(id))
	changed.emit()
	return true

func move_error(source: int, target: int) -> String:
	if source not in range(4) or target not in range(4) or slots[source].is_empty():
		return "请选择物品"
	var id := slots[source]
	if source == target or slots[target] == id:
		return ""
	if _items.player.injury_level >= 2 and (target == 2 or (source == 2 and not slots[target].is_empty())):
		return "重伤时右手无法使用"
	if _items.definition_for(id).two_handed:
		return "大物品不能放入口袋" if target not in [1, 2] else "请先腾空双手"
	if not slots[target].is_empty() and _items.definition_for(slots[target]).two_handed:
		return "请先移走双手物品"
	return ""

func move_item(source: int, target: int) -> bool:
	if not move_error(source, target).is_empty():
		return false
	if slots[source] == slots[target]:
		return true
	var previous := slots[target]
	var old_source := occupied_slots(slots[source])
	var old_target := occupied_slots(previous)
	var moving := slots[source]
	slots[target] = slots[source]
	slots[source] = previous
	equipment_changed.emit(moving, old_source, occupied_slots(moving))
	if not previous.is_empty():
		equipment_changed.emit(previous, old_target, occupied_slots(previous))
	changed.emit()
	return true

func remove(id: StringName) -> void:
	var previous := occupied_slots(id)
	for index in range(4):
		if slots[index] == id:
			slots[index] = &""
	if active_id == id:
		active_id = &""
	if not previous.is_empty():
		equipment_changed.emit(id, previous, [])
	changed.emit()

func hands_occupied() -> bool:
	return not slots[1].is_empty() or not slots[2].is_empty()

func occupied_slots(id: StringName) -> Array:
	var result: Array = []
	if not id.is_empty():
		for index in range(4):
			if slots[index] == id:
				result.append(index)
	return result

func is_held(id: StringName) -> bool:
	return not id.is_empty() and (slots[1] == id or slots[2] == id)

func select_for_use(id: StringName) -> void:
	active_id = id if is_held(id) else &""

func selected_hand_item() -> StringName:
	if is_held(active_id):
		return active_id
	for index in [1, 2]:
		if not slots[index].is_empty():
			return slots[index]
	return &""
