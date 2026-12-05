extends Node

## 系统 4：实例唯一归属、拾取丢弃、记录、跨区域恢复。Loop 只调用回位入口。
signal changed
signal picked_up(id: StringName)
signal noise_emitted(room_id: StringName, position: Vector2, strength: float, kind: StringName)
const PickupScene = preload("res://Scenes/Items/ItemPickup.tscn")
var registered_loop: Node
var pickup_guard: Callable
var catalog := HotelItemCatalog.new()
var inventory: Node
var world: Node
var player: CharacterBody2D
var hud: CanvasLayer
var state: Node
var instances: Dictionary:
	get:
		return state.item_instances

func configure(world_controller: Node, player_node: CharacterBody2D, hud_node: CanvasLayer, inventory_node: Node) -> void:
	world = world_controller
	player = player_node
	hud = hud_node
	inventory = inventory_node
	state = get_node("/root/GameState")
	inventory.configure(self)
	inventory.slots.assign(state.item_slots)
	inventory.changed.connect(_inventory_changed)
	player.injury_changed.connect(_injury_changed)
	initialize_records()
	world.room_changed.connect(restore_room)
	restore_room(world.current_room)

func definition_for(id: StringName) -> HotelItemDefinition:
	return catalog.get_definition(instances[id].type_id) if instances.has(id) else null

func _inventory_changed() -> void:
	state.item_slots = inventory.slots.duplicate()
	changed.emit()

func restore_room(room: HotelRoom) -> void:
	# 设计器摆放只登记一次来源，再以全局记录决定实际归属与位置。
	var present: Dictionary = {}
	for node in room.get_node("Contents").get_children():
		if not node is HotelInteractable or not "instance_id" in node:
			continue
		var id: StringName = node.instance_id
		if id.is_empty() or catalog.get_definition(node.type_id) == null or present.has(id):
			push_error("物品实例 ID 或类型配置无效：%s" % id)
			node.queue_free()
			continue
		if not instances.has(id):
			register_instance(id, node.type_id, room.room_id, node.position)
		var record: Dictionary = instances[id]
		if record.owner != &"world" or record.room_id != room.room_id:
			node.queue_free()
			continue
		node.position = record.position
		node.configure(self)
		present[id] = true
	for id in instances:
		var record: Dictionary = instances[id]
		if record.owner == &"world" and record.room_id == room.room_id and not present.has(id):
			_spawn(id, room)
	changed.emit()

func _spawn(id: StringName, room: HotelRoom) -> void:
	var node := PickupScene.instantiate()
	node.instance_id = id
	node.type_id = instances[id].type_id
	node.position = instances[id].position
	room.get_node("Contents").add_child(node)
	node.configure(self)

func pick_up(pickup: HotelInteractable, interaction: Node) -> bool:
	if get_tree().paused or interaction.reading or world.transitioning or not player.control_enabled:
		return false
	if not is_instance_valid(pickup) or pickup.is_queued_for_deletion() or not world.current_room.is_ancestor_of(pickup) or not pickup.is_available(player):
		return false
	var id: StringName = pickup.instance_id
	if not instances.has(id) or instances[id].owner != &"world":
		return false
	if pickup_guard.is_valid():
		var reason: String = pickup_guard.call(id)
		if not reason.is_empty():
			hud.show_notice(reason)
			return false
	var definition := definition_for(id)
	if not definition.portable:
		return false
	if definition.evidence:
		instances[id].owner = &"evidence"
		state.evidence_content[id] = {"title": definition.display_name, "body": definition.evidence_body}
		state.discover_evidence(id)
	elif definition.record_only:
		instances[id].owner = &"record"
		state.item_records[definition.type_id] = definition.display_name
	else:
		var error: String = inventory.placement_error(id)
		if not error.is_empty():
			hud.show_notice(error)
			return false
		instances[id].owner = &"inventory"
		inventory.insert(id)
	pickup.queue_free()
	hud.show_notice("已收集：%s" % definition.display_name)
	changed.emit()
	picked_up.emit(id)
	return true

func move_item(source: int, target: int) -> bool:
	return inventory.move_item(source, target)

func drop_item(id: StringName) -> bool:
	if inventory.find_slot(id) < 0 or not is_instance_valid(world.current_room) or world.transitioning:
		return false
	var room: HotelRoom = world.current_room
	var point: Vector2 = room.to_local(player.global_position) + Vector2(player.facing_direction * 42, 0)
	point.x = clampf(point.x, 35, room.room_size.x - 35)
	point.y = room.surface_y(point.x)
	instances[id].owner = &"world"
	instances[id].room_id = room.room_id
	instances[id].position = point
	inventory.remove(id)
	_spawn(id, room)
	noise_emitted.emit(room.room_id, point, 1.0, &"drop")
	changed.emit()
	return true

func register_instance(id: StringName, type_id: StringName, room_id: StringName, point: Vector2) -> bool:
	if id.is_empty() or instances.has(id) or catalog.get_definition(type_id) == null:
		return false
	var definition: HotelItemDefinition = catalog.get_definition(type_id)
	instances[id] = {"type_id": type_id, "owner": &"world", "room_id": room_id,
		"position": point, "origin_room": room_id, "origin_position": point,
		"enabled": false, "uses_left": definition.max_uses, "remaining": 0.0}
	return true

func consume(id: StringName) -> bool:
	if not instances.has(id) or instances[id].owner != &"inventory":
		return false
	if is_critical(id):
		return_to_origin(id)
		refresh_instance(id)
		changed.emit()
		return true
	instances[id].owner = &"consumed"
	instances[id].enabled = false
	retire_components(id)
	inventory.remove(id)
	changed.emit()
	return true

func consume_charge(id: StringName) -> bool:
	if not instances.has(id) or int(instances[id].uses_left) == 0:
		return false
	if int(instances[id].uses_left) > 0:
		instances[id].uses_left -= 1
	changed.emit()
	return true

func has_held_type(type_id: StringName) -> bool:
	for index in [1, 2]:
		var id: StringName = inventory.slots[index]
		if not id.is_empty() and definition_for(id).type_id == type_id:
			return true
	return false

func transfer_records_to_corpse(corpse_id: StringName) -> bool:
	# 系统4提供转移契约。Loop尚未触发实际死亡或生成尸体。
	if corpse_id.is_empty():
		return false
	for id in instances:
		var record: Dictionary = instances[id]
		if record.owner == &"record":
			record.owner = &"corpse"
			record["corpse_id"] = corpse_id
	state.item_records.clear()
	changed.emit()
	return true

func recover_records_from_corpse(corpse_id: StringName) -> int:
	var recovered := 0
	if corpse_id.is_empty():
		return recovered
	for id in instances:
		var record: Dictionary = instances[id]
		if record.owner == &"corpse" and record.get("corpse_id", &"") == corpse_id and definition_for(id).record_only:
			record.owner = &"record"
			record.erase("corpse_id")
			var definition := definition_for(id)
			state.item_records[definition.type_id] = definition.display_name
			recovered += 1
	changed.emit()
	return recovered

func toggle_flashlight() -> bool:
	for id in inventory.slots:
		if not id.is_empty() and definition_for(id).flashlight:
			instances[id].enabled = not instances[id].enabled
			changed.emit()
			return true
	return false

func has_record(type_id: StringName) -> bool:
	return state.item_records.has(type_id)

func return_confirmed_items_to_403() -> void:
	# 尚无死亡流程，不推定其他道具的换轮策略；不触碰 Loop 的累计时间。
	for id in instances:
		if not definition_for(id).return_to_403:
			continue
		inventory.remove(id)
		instances[id].owner = &"world"
		instances[id].room_id = &"room_403"
		instances[id].position = instances[id].origin_position
		instances[id].enabled = false
		instances[id].remaining = 0.0
		if instances[id].type_id == &"alarm":
			instances[id].alarm_phase = "idle"
			instances[id].alarm_left = 0.0
	if is_instance_valid(world.current_room):
		for node in world.current_room.get_node("Contents").get_children():
			if "instance_id" in node and instances.has(node.instance_id) and definition_for(node.instance_id).return_to_403:
				world.current_room.get_node("Contents").remove_child(node)
				node.queue_free()
		restore_room(world.current_room)
	changed.emit()


func initialize_records() -> void:
	if state.items_initialized:
		return
	state.items_initialized = true
	for type_id in [&"pager", &"card_402"]:
		var id := StringName("initial_" + str(type_id))
		register_instance(id, type_id, &"room_403", Vector2(280 if type_id == &"pager" else 340, 520))
		instances[id].owner = &"record"
		state.item_records[type_id] = catalog.get_definition(type_id).display_name


func is_critical(id: StringName) -> bool:
	if not instances.has(id):
		return false
	if definition_for(id).critical:
		return true
	for material in instances[id].get("materials", []):
		if is_critical(material):
			return true
	return false


func return_to_origin(id: StringName) -> void:
	var record: Dictionary = instances[id]
	record.owner = &"world"
	record.room_id = record.origin_room
	record.position = record.origin_position
	record.erase("corpse_id")
	record.erase("container_id")
	record.enabled = false
	inventory.remove(id)


func clear_old_corpse(corpse_id: StringName) -> void:
	for id in instances:
		var record: Dictionary = instances[id]
		if record.owner != &"corpse" or record.get("corpse_id", &"") != corpse_id:
			continue
		if is_critical(id):
			return_to_origin(id)
		else:
			record.owner = &"destroyed"
			retire_components(id)
			record.enabled = false
			record.erase("corpse_id")


func retire_components(id: StringName) -> void:
	# 普通成品耗尽时内含材料一同退役，避免存档悬空归属。
	for material in instances[id].get("materials", []):
		retire_components(material)
		instances[material].owner = &"consumed"
		instances[material].erase("container_id")
	instances[id].erase("materials")


func _injury_changed(level: int) -> void:
	if level < 2:
		return
	var right: StringName = inventory.slots[2]
	if not right.is_empty():
		drop_item(right)


func protect_critical_items() -> void:
	# 合法合成应使用bind_materials；直接误消耗的关键物品在换轮时保底。
	for id in instances:
		if is_critical(id) and instances[id].owner in [&"consumed", &"destroyed"]:
			return_to_origin(id)


func bind_materials(product_id: StringName, material_ids: Array) -> bool:
	# 材料归属到产物，回溯成品时不能再复制材料。
	if not instances.has(product_id) or material_ids.is_empty() or instances[product_id].has("materials"):
		return false
	var unique := {}
	for id in material_ids:
		if id == product_id or not instances.has(id) or unique.has(id) or _contains_material(id, product_id) or instances[id].owner not in [&"inventory", &"world", &"consumed"]:
			return false
		unique[id] = true
	instances[product_id].materials = material_ids.duplicate()
	for id in material_ids:
		inventory.remove(id)
		instances[id].owner = &"component"
		instances[id].container_id = product_id
	changed.emit()
	return true


func _contains_material(id: StringName, target: StringName) -> bool:
	for material in instances[id].get("materials", []):
		if material == target or _contains_material(material, target):
			return true
	return false


func refresh_current_room() -> void:
	for node in world.current_room.get_node("Contents").get_children():
		if "instance_id" in node:
			world.current_room.get_node("Contents").remove_child(node)
			node.queue_free()
	restore_room(world.current_room)


func create_crafted_item(type_id: StringName, material_ids: Array, on_ground: bool) -> StringName:
	# 同步事务：中途不向UI或存档观察者发布半成品。
	var snapshot: Dictionary = instances.duplicate(true)
	var old_slots: Array = inventory.slots.duplicate()
	var old_active: StringName = inventory.active_id
	var point: Vector2 = world.current_room.to_local(player.global_position)
	point.x = clampf(point.x, 35, world.current_room.room_size.x - 35)
	point.y = world.current_room.surface_y(point.x)
	var serial := instances.size()
	var id := StringName("crafted_%s_%d" % [type_id, serial])
	while instances.has(id):
		serial += 1
		id = StringName("crafted_%s_%d" % [type_id, serial])
	var items_blocked := is_blocking_signals()
	var inventory_blocked: bool = inventory.is_blocking_signals()
	set_block_signals(true)
	inventory.set_block_signals(true)
	var success := register_instance(id, type_id, world.current_room.room_id, point)
	if success:
		success = bind_materials(id, material_ids)
	if success:
		for material in material_ids:
			instances[material].enabled = false
			instances[material].remaining = 0.0
			if is_critical(material):
				instances[id].origin_room = instances[material].origin_room
				instances[id].origin_position = instances[material].origin_position
		if not on_ground:
			instances[id].owner = &"inventory"
			success = inventory.insert(id)
			if success and not definition_for(id).two_handed:
				for index in [1, 2]:
					if material_ids.has(old_slots[index]) and inventory.slots[index].is_empty() and (index != 2 or player.injury_level < 2):
						inventory.move_item(inventory.find_slot(id), index)
						break
	if not success:
		state.item_instances = snapshot
		inventory.slots.assign(old_slots)
		inventory.active_id = old_active
	inventory.set_block_signals(inventory_blocked)
	set_block_signals(items_blocked)
	if not success:
		return &""
	state.item_slots.assign(inventory.slots)
	refresh_current_room()
	for material in material_ids:
		inventory.equipment_changed.emit(material, [], [])
	inventory.equipment_changed.emit(id, [], inventory.occupied_slots(id))
	inventory.changed.emit()
	changed.emit()
	return id


func refresh_instance(id: StringName) -> void:
	# 单件回位不能重建其他家具或打断正在进行的交互。
	for node in world.current_room.get_node("Contents").get_children():
		if "instance_id" in node and node.instance_id == id:
			world.current_room.get_node("Contents").remove_child(node)
			node.queue_free()
	if instances[id].owner == &"world" and instances[id].room_id == world.current_room.room_id:
		_spawn(id, world.current_room)
