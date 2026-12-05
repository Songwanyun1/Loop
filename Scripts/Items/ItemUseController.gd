extends Node

## 系统4统一使用。Interaction是唯一E入口；外部效果未注册时不提交消耗。
signal use_started(id: StringName)
signal use_cancelled(id: StringName)
signal effect_requested(kind: StringName, context: Dictionary)
var items: Node
var interaction: Node
var active_id: StringName
var elapsed: float = 0.0
var duration: float = 0.0
var _held: bool = false
var _fixture: HotelInteractable
var _start_position: Vector2
var _start_injury: int
var external_handlers: Dictionary = {}

func configure(controller: Node, interaction_controller: Node) -> void:
	items = controller
	interaction = interaction_controller
	items.inventory.equipment_changed.connect(func(_id, _old, _new): cancel())
	items.world.room_changed.connect(func(_room): cancel())

func register_handler(kind: StringName, handler: Callable) -> void:
	external_handlers[kind] = handler

func can_act() -> bool:
	return items != null and not items.player.is_hiding and not get_tree().paused and not interaction.reading and not items.world.transitioning and items.player.control_enabled

func error_for(id: StringName, fixture: bool = false) -> String:
	if not items.instances.has(id):
		return "物品不存在"
	var definition: HotelItemDefinition = items.definition_for(id)
	if items.player.injury_level >= 2 and (definition.working_hands == 2 or definition.two_handed):
		return "重伤时只能使用一只手"
	if not fixture and not items.inventory.is_held(id):
		return "请先把物品拿在手上"
	if fixture and definition.portable:
		return "不是场景操作对象"
	if definition.use_kind.is_empty():
		return "这是材料或记录，不能直接使用"
	if definition.use_kind == &"external":
		if not external_handlers.has(definition.type_id):
			return "待接入：" + definition.pending_system
	if definition.use_kind == &"key":
		return "靠近对应门按 E 使用钥匙"
	if definition.use_kind == &"heal" and items.player.injury_level == 0:
		return "目前没有需要处理的伤势"
	# 操作所需手数包含正拿着此道具的手；不要求同时持道具又空出其槽。
	var occupied: Array = items.inventory.occupied_slots(id)
	if definition.working_hands == 2:
		for index in [1, 2]:
			if not items.inventory.slots[index].is_empty() and index not in occupied:
				return "请先腾空另一只手"
	if fixture and items.inventory.hands_occupied():
		return "请先腾空双手"
	if definition.use_kind == &"flame":
		if not items.has_held_type(&"hairspray") or not items.has_held_type(&"lighter"):
			return "需要双手分别拿着发胶和打火机"
		var fuel := _fuel_id()
		if int(items.instances[fuel].uses_left) == 0:
			return "发胶已经用尽"
	if int(items.instances[id].uses_left) == 0:
		return "物品使用次数已耗尽"
	return ""

func _fuel_id() -> StringName:
	for index in [1, 2]:
		var id: StringName = items.inventory.slots[index]
		if not id.is_empty() and items.definition_for(id).type_id == &"hairspray":
			return id
	return &""

func begin_selected() -> bool:
	if not active_id.is_empty():
		return false
	_fixture = null
	return _begin(items.inventory.selected_hand_item(), false)

func begin_fixture(target: HotelInteractable) -> bool:
	if not active_id.is_empty() or not can_act() or not is_instance_valid(target) or not target.is_available(items.player):
		return false
	_fixture = target
	return _begin(target.instance_id, true)

func _begin(id: StringName, fixture: bool) -> bool:
	if not can_act() or not active_id.is_empty():
		return false
	var reason := error_for(id, fixture)
	if not reason.is_empty():
		items.hud.show_notice(reason)
		return false
	active_id = id
	elapsed = 0.0
	duration = items.definition_for(id).use_seconds
	_start_position = items.player.global_position
	_start_injury = items.player.injury_level
	_held = true
	use_started.emit(id)
	if duration <= 0:
		_commit()
	return true

func release() -> void:
	_held = false
	if not active_id.is_empty() and items.definition_for(active_id).use_kind == &"melee":
		return
	cancel()

func cancel() -> void:
	if active_id.is_empty():
		return
	var previous := active_id
	active_id = &""
	_fixture = null
	elapsed = 0.0
	use_cancelled.emit(previous)
	if items != null:
		items.hud.show_interaction_prompt("")

func _physics_process(delta: float) -> void:
	if items == null:
		return
	_update_world_devices(delta)
	if active_id.is_empty():
		return
	if (not _held and items.definition_for(active_id).use_kind != &"melee") or not can_act() or items.player.global_position.distance_to(_start_position) > 2 or items.player.injury_level != _start_injury:
		cancel()
		return
	if not is_instance_valid(_fixture) and not items.inventory.is_held(active_id):
		cancel()
		return
	if is_instance_valid(_fixture) and not _fixture.is_available(items.player):
		cancel()
		return
	elapsed += delta
	items.hud.show_interaction_prompt("使用 · %s  %d%%" % [items.definition_for(active_id).display_name, mini(100, int(elapsed / duration * 100))])
	if elapsed >= duration:
		_commit()

func _commit() -> void:
	var id := active_id
	var fixture := is_instance_valid(_fixture)
	var reason := error_for(id, fixture)
	if not reason.is_empty():
		cancel()
		items.hud.show_notice(reason)
		return
	var definition: HotelItemDefinition = items.definition_for(id)
	var kind := definition.use_kind
	var context := {"instance_id": id, "type_id": definition.type_id, "room_id": items.world.current_room.room_id,
		"position": items.player.global_position, "direction": Vector2(items.player.facing_direction, 0)}
	# 在发出装备变化信号前结束当前动作，避免重复提交。
	active_id = &""
	_fixture = null
	if kind == &"heal":
		if not items.player.restore_injury(definition.heal_levels):
			return
		items.consume(id)
	elif kind == &"radio":
		items.instances[id].enabled = not items.instances[id].enabled
		items.instances[id].remaining = 20.0 if items.instances[id].enabled else 0.0
	elif kind == &"flashlight":
		items.instances[id].enabled = not items.instances[id].enabled
	elif kind == &"melee":
		items.drop_item(id)
		items.noise_emitted.emit(context.room_id, context.position, 2.0, &"swing")
	elif kind == &"throw":
		items.consume(id)
		var landing: Vector2 = context.position + context.direction * 240
		landing.x = clampf(landing.x, 24, items.world.current_room.room_size.x - 24)
		landing.y = items.world.current_room.floor_y
		context["landing"] = landing
		context["flight_left"] = 0.45
		context["kind"] = &"bottle_flight"
		items.state.item_effects.append(context.duplicate(true))
	elif kind == &"spray" or kind == &"flame":
		var charge_id := _fuel_id() if kind == &"flame" else id
		if not items.consume_charge(charge_id):
			return
		items.noise_emitted.emit(context.room_id, context.position, 3.0, kind)
	elif kind == &"tear":
		# 固定物转换成地面材料，不要求背包提前空出两格。
		items.instances[id].owner = &"consumed"
		for index in range(2):
			var product_id := StringName(str(id) + "_cloth_" + str(index))
			items.register_instance(product_id, &"cloth", context.room_id, _start_position + Vector2(index * 32 - 16, 0))
		for child in items.world.current_room.get_node("Contents").get_children():
			if "instance_id" in child and child.instance_id == id:
				child.queue_free()
		items.restore_room(items.world.current_room)
	elif kind == &"external":
		if not external_handlers[definition.type_id].call(context):
			items.hud.show_notice("条件未满足，物品保留")
			return
	items.changed.emit()
	effect_requested.emit(kind, context)
	items.hud.show_notice("已使用：" + definition.display_name)

func _update_world_devices(delta: float) -> void:
	# 设备运行数据属于实例，区域卸载不停止已启动的收音机。
	for id in items.instances:
		var record: Dictionary = items.instances[id]
		if record.type_id != &"radio" or not record.enabled:
			continue
		record.remaining = maxf(0, float(record.remaining) - delta)
		if record.owner == &"world":
			items.noise_emitted.emit(record.room_id, record.position, 2.0, &"radio")
		if record.remaining <= 0:
			record.enabled = false
			items.changed.emit()
	for effect in items.state.item_effects:
		if effect.kind == &"bottle_flight":
			effect.flight_left -= delta
			if effect.flight_left <= 0:
				effect.kind = &"glass"
				effect.position = effect.landing
				items.noise_emitted.emit(effect.room_id, effect.position, 3.0, &"glass_break")
