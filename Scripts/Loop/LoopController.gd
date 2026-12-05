extends Node

## 系统8编排；数据归GameState，物品归Items，场景归World。
signal loop_started(number: int)
signal death_started(cause: StringName)
signal game_restored
signal before_snapshot
const CorpseScene = preload("res://Scenes/World/Corpse.tscn")
const ClockScript = preload("res://Scripts/Loop/GameClock.gd")
const SaveScript = preload("res://Scripts/Loop/SaveManager.gd")
const WindowScene = preload("res://Scenes/UI/LoopWindow.tscn")
var state: Node
var player: CharacterBody2D
var world: Node
var items: Node
var interaction: Node
var bag: CanvasLayer
var hud: CanvasLayer
var clock: Node
var window: CanvasLayer
var saves = SaveScript.new()
var busy: bool = false
var autosave_enabled: bool = true
var preview_mode: bool = false
var _save_queued: bool = false

func configure(main: Node, persistence: bool, save_path: String = "user://savegame.json") -> void:
	state = get_node("/root/GameState")
	player = main.get_node("Player")
	world = main.get_node("WorldController")
	items = main.get_node("ItemWorldController")
	interaction = main.get_node("InteractionController")
	bag = main.get_node("InventoryWindow")
	hud = main.get_node("HUD")
	autosave_enabled = persistence
	preview_mode = main.room_preview
	saves.path = save_path
	clock = ClockScript.new()
	clock.name = "GameClock"
	add_child(clock)
	clock.configure(self)
	saves.configure(world, items.catalog)
	window = WindowScene.instantiate()
	window.name = "LoopWindow"
	add_child(window)
	window.configure(self)
	world.room_changed.connect(_restore_corpse)
	world.travel_finished.connect(queue_autosave)
	state.evidence_discovered.connect(func(_id): queue_autosave())
	state.progress_changed.connect(queue_autosave)
	_restore_corpse(world.current_room)
	items.registered_loop = self
	interaction.item_use.register_handler(&"alarm", func(context): return window.open_alarm(context.instance_id))
	player.death_requested.connect(request_death)
	if persistence:
		get_tree().auto_accept_quit = false
		window.open_menu(true)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and autosave_enabled:
		if not busy and not world.transitioning:
			window.save_and_quit()
		else:
			hud.show_notice("请等待当前转场完成后退出")

func queue_autosave() -> void:
	if not autosave_enabled or busy or _save_queued:
		return
	# 主线初始化会写临时调查目标；启动选择前不得覆盖玩家旧档。
	if window != null and window._startup:
		return
	_save_queued = true
	_flush_autosave.call_deferred()

func _flush_autosave() -> void:
	_save_queued = false
	if not busy and not world.transitioning:
		save_now()

func snapshot() -> Dictionary:
	before_snapshot.emit()
	state.world_flags.layout_revision = 2
	state.item_slots.assign(items.inventory.slots)
	state.player_record = {"room_id": world.current_room.room_id, "position": world.current_room.to_local(player.global_position),
		"facing": player.facing_direction, "injury": player.injury_level}
	return state.export_snapshot()

func save_now() -> bool:
	if busy or world.transitioning:
		return false
	if not saves.save_game(snapshot()):
		hud.show_notice("保存失败：" + saves.last_error)
		return false
	return true

func load_game() -> bool:
	if busy or world.transitioning:
		return false
	var data: Dictionary = saves.load_game()
	if data.is_empty():
		hud.show_notice("读取失败：" + saves.last_error)
		return false
	preload("res://Scripts/World/LayoutMigration.gd").migrate(data, world)
	var prepared = world._prepare_room(StringName(data.player_record.room_id), &"Default")
	if prepared == null:
		return false
	prepared.free()
	busy = true
	_close_interfaces()
	state.import_snapshot(data)
	items.inventory.slots.assign(state.item_slots)
	items.inventory.active_id = &""
	world.restore_location(StringName(state.player_record.room_id), state.player_record.position)
	player.injury_level = int(state.player_record.injury)
	player.injury_changed.emit(player.injury_level)
	player.facing_direction = int(state.player_record.facing)
	player.visual.scale.x = player.facing_direction
	player.dead = false
	var effects := get_parent().get_node_or_null("ItemEffects")
	if effects != null:
		effects.flashes.clear()
		effects._glass_contacts.clear()
	player.set_control_enabled(true)
	items.changed.emit()
	busy = false
	game_restored.emit()
	hud.show_notice("已从备份恢复存档" if saves.recovered_backup else "已恢复存档")
	return true

func new_game() -> bool:
	if busy or world.transitioning:
		return false
	busy = true
	_close_interfaces()
	state.start_new_run()
	items.inventory.slots.assign(state.item_slots)
	items.inventory.active_id = &""
	items.initialize_records()
	world.restore_location(&"room_403")
	player.reset_for_loop()
	items.changed.emit()
	busy = false
	loop_started.emit(state.loop_number)
	if autosave_enabled:
		if save_now() and FileAccess.file_exists(saves.path + ".bak"):
			DirAccess.remove_absolute(saves.path + ".bak")
	return true

func _close_interfaces() -> void:
	var puzzle_window := get_parent().get_node_or_null("PuzzleWindow")
	if puzzle_window != null:
		puzzle_window.close_window()
	var crafting_window := get_parent().get_node_or_null("CraftingWindow")
	if crafting_window != null:
		crafting_window.close_window()
	window.close_window(true)
	interaction.close_reading()
	bag.close_inventory()
	if get_viewport().gui_is_dragging():
		get_viewport().gui_cancel_drag()
	bag.end_drag()
	interaction.item_use.cancel()
	get_tree().paused = false
	interaction.modal_open = false
	interaction.refresh_targets()

func request_death(cause: StringName = &"unknown") -> bool:
	if busy or world.transitioning:
		return false
	busy = true
	death_started.emit(cause)
	_die.call_deferred(cause)
	return true

func _die(cause: StringName) -> void:
	_close_interfaces()
	player.dead = true
	player.set_control_enabled(false)
	var room_id: StringName = world.current_room.room_id
	var point: Vector2 = world.current_room.to_local(player.global_position)
	var hint := death_hint(cause)
	state.remember_death(cause, room_id, hint)
	if not state.corpse.is_empty():
		items.clear_old_corpse(StringName(state.corpse.id))
	clock.cancel_alarms()
	items.return_confirmed_items_to_403()
	var corpse_id := StringName("corpse_" + str(state.loop_number))
	state.corpse = {"id": corpse_id, "room_id": room_id, "position": point,
		"slots": items.inventory.slots.duplicate(), "cause": cause, "whisper": hint, "loop_number": state.loop_number}
	for id in items.inventory.slots.duplicate():
		if id.is_empty():
			continue
		items.instances[id].owner = &"corpse"
		items.instances[id].corpse_id = corpse_id
		items.inventory.remove(id)
	items.transfer_records_to_corpse(corpse_id)
	items.protect_critical_items()
	await hud.fade_to(1.0)
	state.loop_number += 1
	state.loop_seconds = 0.0
	world.restore_location(&"room_403")
	player.reset_for_loop()
	player.set_control_enabled(false)
	await get_tree().physics_frame
	await hud.fade_to(0.0)
	player.set_control_enabled(true)
	busy = false
	loop_started.emit(state.loop_number)
	queue_autosave()
	hud.show_notice("第%d轮 · 回到403，死亡提示已记入笔记" % state.loop_number)

func death_hint(cause: StringName) -> String:
	var hints := {&"door_403": "门外有危险。先观察猫眼，再用隔壁的声响引开它。",
		&"monster": "留意脚步和退路，不要让它堵住你。", &"darkness": "黑暗正在侵蚀你，找到手电。",
		&"glass": "地面的碎玻璃也会伤到你。", &"fall": "先确认落脚点与返回的路。",
		&"wardrobe_seen": "它看见你进了柜子。先甩开视线，再躲藏。"}
	return hints.get(cause, "记住这次失败的位置，下一次给自己留一条退路。")

func _restore_corpse(room: HotelRoom) -> void:
	for child in room.get_node("Contents").get_children():
		if child.get_script() == preload("res://Scripts/Loop/Corpse.gd"):
			room.get_node("Contents").remove_child(child)
			child.queue_free()
	if state.corpse.is_empty() or state.corpse.room_id != room.room_id:
		return
	var corpse := CorpseScene.instantiate()
	corpse.position = state.corpse.position
	corpse.loop = self
	room.get_node("Contents").add_child(corpse)

func take_from_corpse(slot: int, target_slot: int = -1) -> bool:
	if not can_manage_corpse() or slot not in range(4):
		return false
	var id: StringName = state.corpse.slots[slot]
	if id.is_empty() or not _can_place_in_inventory(id, target_slot):
		return false
	items.instances[id].owner = &"inventory"
	items.instances[id].erase("corpse_id")
	if target_slot < 0:
		items.inventory.insert(id)
	else:
		_place_inventory(id, target_slot)
	for index in range(4):
		if state.corpse.slots[index] == id:
			state.corpse.slots[index] = &""
	items.changed.emit()
	queue_autosave()
	return true

func put_in_corpse(slot: int, target_slot: int = -1) -> bool:
	if not can_manage_corpse() or slot not in range(4):
		return false
	var id: StringName = items.inventory.slots[slot]
	if id.is_empty():
		return false
	var slots: Array = state.corpse.slots
	if items.definition_for(id).two_handed:
		if not str(slots[1]).is_empty() or not str(slots[2]).is_empty():
			return false
		slots[1] = id
		slots[2] = id
	else:
		var index := target_slot if target_slot >= 0 else slots.find(&"")
		if index < 0:
			return false
		if not slots[index].is_empty():
			return false
		slots[index] = id
	items.instances[id].owner = &"corpse"
	items.instances[id].corpse_id = state.corpse.id
	items.inventory.remove(id)
	items.changed.emit()
	queue_autosave()
	return true


func _can_place_in_inventory(id: StringName, target_slot: int) -> bool:
	if player.injury_level >= 2 and (target_slot == 2 or items.definition_for(id).two_handed):
		return false
	if target_slot < 0:
		return items.inventory.placement_error(id).is_empty()
	if target_slot not in range(4):
		return false
	var definition: HotelItemDefinition = items.definition_for(id)
	if definition.two_handed:
		return target_slot in [1, 2] and items.inventory.slots[1].is_empty() and items.inventory.slots[2].is_empty()
	return items.inventory.slots[target_slot].is_empty()


func _place_inventory(id: StringName, target_slot: int) -> void:
	if items.definition_for(id).two_handed:
		items.inventory.slots[1] = id
		items.inventory.slots[2] = id
	else:
		items.inventory.slots[target_slot] = id
	items.inventory.equipment_changed.emit(id, [], items.inventory.occupied_slots(id))
	items.inventory.changed.emit()


func recover_record_from_corpse(id: StringName) -> bool:
	if not can_manage_corpse() or not items.instances.has(id):
		return false
	var record: Dictionary = items.instances[id]
	var definition: HotelItemDefinition = items.definition_for(id)
	if record.owner != &"corpse" or record.get("corpse_id", &"") != state.corpse.id or not definition.record_only:
		return false
	items.instances[id].owner = &"record"
	items.instances[id].erase("corpse_id")
	items.state.item_records[definition.type_id] = definition.display_name
	items.changed.emit()
	queue_autosave()
	return true


func move_corpse_drag(data: Dictionary, target_side: int, target_index: int, target_record: bool) -> bool:
	if not can_manage_corpse() or target_side not in [0, 1] or target_index not in range(4):
		return false
	var id: StringName = data.get("id", &"")
	var source_record := not StringName(data.get("record_id", &"")).is_empty()
	if source_record:
		return target_side == 0 and target_record and recover_record_from_corpse(id)
	if target_record:
		return false
	var source_side := int(data.get("side", -1))
	var source_index := int(data.get("index", -1))
	if source_side not in [0, 1] or source_index not in range(4):
		return false
	if source_side == target_side and source_index == target_index:
		return false
	if source_side == 0 and target_side == 0:
		return items.inventory.move_item(source_index, target_index)
	if source_side == 1 and target_side == 1:
		return _move_within_corpse(source_index, target_index)
	if source_side == 0 and target_side == 1:
		if state.corpse.slots[target_index].is_empty():
			return put_in_corpse(source_index, target_index)
		return exchange_corpse(source_index, target_index)
	if items.inventory.slots[target_index].is_empty():
		return take_from_corpse(source_index, target_index)
	return exchange_corpse(target_index, source_index)


func _move_within_corpse(source: int, target: int) -> bool:
	var slots: Array = state.corpse.slots
	var id: StringName = slots[source]
	if id.is_empty():
		return false
	var definition: HotelItemDefinition = items.definition_for(id)
	if definition.two_handed:
		if target not in [1, 2] or not slots[1].is_empty() or not slots[2].is_empty():
			return false
		slots[1] = id
		slots[2] = id
	else:
		var other: StringName = slots[target]
		if not other.is_empty() and items.definition_for(other).two_handed:
			return false
		slots[target] = id
		slots[source] = other
	items.changed.emit()
	queue_autosave()
	return true

func can_touch_corpse() -> bool:
	if player.injury_level >= 2 and not items.inventory.slots[1].is_empty():
		hud.show_notice("请先腾出可用的左手查看尸体")
		return false
	if busy or world.transitioning or state.corpse.is_empty() or world.current_room.room_id != state.corpse.room_id:
		return false
	if items.inventory.hands_occupied() and not items.inventory.slots[1].is_empty() and not items.inventory.slots[2].is_empty():
		hud.show_notice("请先腾出一只手查看尸体")
		return false
	return world.current_room.to_local(player.global_position).distance_to(state.corpse.position) <= 90

func can_manage_corpse() -> bool:
	# 打开后可整理成双手占满；不重复要求空手，但始终校验房间和范围。
	return not busy and window.mode == "corpse" and not state.corpse.is_empty() and world.current_room.room_id == state.corpse.room_id and world.current_room.to_local(player.global_position).distance_to(state.corpse.position) <= 90

func _place_exchange(slots: Array, id: StringName, index: int) -> bool:
	if items.definition_for(id).two_handed:
		if not str(slots[1]).is_empty() or not str(slots[2]).is_empty():
			return false
		slots[1] = id
		slots[2] = id
	else:
		if not str(slots[index]).is_empty():
			return false
		slots[index] = id
	return true

func exchange_corpse(own_index: int, dead_index: int) -> bool:
	if not can_manage_corpse() or own_index not in range(4) or dead_index not in range(4):
		return false
	var own: Array = items.inventory.slots.duplicate()
	var other: Array = state.corpse.slots.duplicate()
	var a: StringName = own[own_index]
	var b: StringName = other[dead_index]
	if player.injury_level >= 2 and (own_index == 2 or items.definition_for(b).two_handed):
		return false
	if a.is_empty() or b.is_empty():
		return false
	for index in range(4):
		if own[index] == a:
			own[index] = &""
		if other[index] == b:
			other[index] = &""
	if not _place_exchange(own, b, own_index) or not _place_exchange(other, a, dead_index):
		return false
	# 全部验证后一次提交，失败不会只交换一半。
	items.instances[a].owner = &"corpse"
	items.instances[a].corpse_id = state.corpse.id
	items.instances[b].owner = &"inventory"
	items.instances[b].erase("corpse_id")
	state.corpse.slots = other
	items.inventory.slots.assign(own)
	items.inventory.active_id = &""
	items.inventory.changed.emit()
	items.changed.emit()
	queue_autosave()
	return true
