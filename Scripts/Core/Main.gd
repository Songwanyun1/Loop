extends Node2D
## 最小可玩闭环：403 出生 / 房间转场 / 物品 / 死亡尸体 / 持久化电闸 / 出口。
const ACTION_SCENE = preload("res://Scenes/World/PrototypeAction.tscn")
const PICKUP_SCENE = preload("res://Scenes/Items/ItemPickup.tscn")
const CORPSE_SCENE = preload("res://Scenes/World/Corpse.tscn")

var zone: StringName = &"room403"
var location_title: String = "403 · 醒来的房间"
var busy: bool = false
var won: bool = false
var exit_progress: float = 0.0
var exit_working: bool = false
var actions: Dictionary = {}
var exit_action: HotelInteractable
var pickup_origin: Vector2

func _ready() -> void:
	GameState.reset_run()
	$Player.game = self
	$Monster.game = self
	for floor_node in $Hotel.get_children():
		floor_node.get_node("Background/FloorLabel").hide()
	setup_rooms()
	setup_stairs()
	var room: Node = $Hotel/Floor4/Rooms/Room403
	pickup_origin = room.global_position + Vector2(680, 510)
	spawn_pickup(pickup_origin)
	add_action(room, "Observe", Vector2(240, 510), "observe", "猫眼 / 听门外脚步", &"observe403")
	add_action($Hotel/Floor4, "Radio", Vector2(85, 510), "radio", "收音机 · 诱饵", &"radio4")
	add_action($Hotel/Floor3, "PowerSwitch", Vector2(610, 510), "switch", "电闸 · 永久关闭追逐", &"power_switch")
	exit_action = add_action($Hotel/Floor2, "Exit", Vector2(260, 510), "exit", "出口 · 需要撬棍", &"exit2")
	var inventory: Node = $Player/Inventory
	inventory.inventory_changed.connect(func(): $HUD.refresh_inventory(inventory))
	$HUD.refresh_inventory(inventory)
	$LoopController.place_player_at_spawn()
	set_location(room403_bounds(), &"room403", "403 · 醒来的房间")
	$Monster.reset_monster()
	notify("你在 403 的床边醒来。右侧拿撬棍，左侧观察门外，再试着离开。", 8.0)
	GameState.world_flag_changed.connect(func(_key, _value): refresh_objective())

func setup_rooms() -> void:
	for floor_number in [4, 3]:
		var floor_node: Node = get_node("Hotel/Floor%d" % floor_number)
		for room in floor_node.get_node("Rooms").get_children():
			var door: Node2D = floor_node.get_node("Transitions/%sDoor" % room.name)
			for child in door.get_children():
				child.hide()
			var flag := StringName("door_" + str(room.room_id))
			var entry: HotelInteractable = add_action(floor_node, "Enter" + room.name, door.position, "portal", room.display_name, flag)
			entry.prompt = "进入 " + room.display_name
			entry.target_position = room.get_node("SpawnPoints/Entry").global_position
			entry.target_bounds = room.get_camera_bounds()
			entry.target_zone = room.room_id
			entry.target_title = room.display_name
			room.get_node("Transitions/ExitToCorridor").hide()
			var back: HotelInteractable = add_action(room, "Return" + room.name, Vector2(80, 510), "portal", "返回走廊", flag)
			back.prompt = "返回 %dF 走廊" % floor_number
			back.target_position = door.global_position + Vector2(65, 0)
			back.target_bounds = floor_bounds(floor_number)
			back.target_zone = StringName("floor%d" % floor_number)
			back.target_title = "%dF · 走廊" % floor_number
			room.get_node("Background/RoomLabel").hide()

func setup_stairs() -> void:
	add_stair(4, 3, 1170, 1100, "下到 3F")
	add_stair(3, 4, 1170, 1100, "上到 4F")
	add_stair(3, 2, 1010, 1100, "下到 2F")
	add_stair(2, 3, 1170, 940, "上到 3F")

func add_stair(from_floor: int, to_floor: int, x: float, arrival_x: float, title: String) -> void:
	var parent_node: Node = get_node("Hotel/Floor%d" % from_floor)
	var action: HotelInteractable = add_action(parent_node, "Stairs%dTo%d" % [from_floor, to_floor], Vector2(x, 510), "portal", title, StringName("stairs_%d_%d" % [from_floor, to_floor]))
	action.prompt = title
	action.target_position = Vector2(arrival_x, (4 - to_floor) * 1000 + 510)
	action.target_bounds = floor_bounds(to_floor)
	action.target_zone = StringName("floor%d" % to_floor)
	action.target_title = "%dF · 走廊" % to_floor

func add_action(parent_node: Node, node_name: String, pos: Vector2, kind: String, title: String, id: StringName) -> HotelInteractable:
	var action: HotelInteractable = ACTION_SCENE.instantiate()
	action.name = node_name
	action.position = pos
	action.action = kind
	action.persistent_id = id
	action.prompt = title
	action.get_node("Label").text = title
	if kind == "portal":
		action.get_node("Visual").color = Color("#627578")
	elif kind == "switch":
		action.get_node("Visual").color = Color("#d8a64e")
	elif kind == "exit":
		action.get_node("Visual").color = Color("#569e75")
	elif kind == "radio" or kind == "observe":
		action.get_node("Visual").polygon = PackedVector2Array([Vector2(-20, -25), Vector2(20, -25), Vector2(20, 20), Vector2(-20, 20)])
		action.get_node("Visual").color = Color("#708ac0")
	parent_node.get_node("Interactables").add_child(action)
	actions[node_name] = action
	return action

func room403_bounds() -> Rect2:
	return $Hotel/Floor4/Rooms/Room403.get_camera_bounds()

func floor_bounds(floor_number: int) -> Rect2:
	return Rect2(Vector2(0, (4 - floor_number) * 1000), Vector2(1280, 720))

func set_location(bounds: Rect2, new_zone: StringName, title: String) -> void:
	zone = new_zone
	location_title = title
	var camera: Camera2D = $Player/Camera2D
	camera.zoom = Vector2(1.34, 1.34) if bounds.size.x < 1280 else Vector2.ONE
	camera.limit_left = int(bounds.position.x)
	camera.limit_top = int(bounds.position.y)
	camera.limit_right = int(bounds.end.x)
	camera.limit_bottom = int(bounds.end.y)
	camera.reset_smoothing()
	camera.force_update_scroll()
	refresh_objective()

func travel_to(pos: Vector2, bounds: Rect2, new_zone: StringName, title: String) -> void:
	if busy or won:
		return
	busy = true
	$Player.input_locked = true
	$HUD.show_prompt("")
	var tween := create_tween()
	tween.tween_property($ScreenFade/Fade, "color:a", 1.0, 0.12)
	await tween.finished
	$Player.global_position = pos
	$Player.velocity = Vector2.ZERO
	set_location(bounds, new_zone, title)
	$Monster.protect_entry()
	tween = create_tween()
	tween.tween_property($ScreenFade/Fade, "color:a", 0.0, 0.12)
	await tween.finished
	busy = false
	$Player.input_locked = false

func refresh_objective() -> void:
	var goal := "拿到 403 的撬棍 → 去三楼关电闸 → 去二楼撬开出口"
	if GameState.get_flag(&"power_off"):
		goal = "电闸已关闭，跨循环保留 · 带撬棍去二楼出口"
	$HUD.set_objective("%s  |  循环 %d  |  %s" % [location_title, GameState.loop_count, goal])

func notify(text: String, seconds: float = 5.0) -> void:
	$HUD.notify(text, seconds)

func toggle_monster_damage() -> void:
	$Monster.damage_enabled = not $Monster.damage_enabled
	$Monster.protect_entry()
	$Monster.update_status()
	$HUD/TestStatus.text = "F9：开启不死亡验证模式  |  F10：模拟死亡，验证尸体与重生" if $Monster.damage_enabled else "验证模式已开启：怪物不造成死亡  |  F9：恢复威胁  |  F10：模拟死亡"
	notify("怪物死亡判定已恢复，获得 4 秒保护。" if $Monster.damage_enabled else "不死亡验证模式已开启。现在可以自由查看场景、取回尸体物品；F10 仍可模拟死亡。")

func observe_corridor() -> void:
	var monster: Node = $Monster
	var relative := "脚步在左侧，正往房门接近。" if monster.global_position.x < 850 else "脚步在右侧，现在离门较远。"
	if GameState.get_flag(&"power_off"):
		relative = "外面已经安静了。电闸没有恢复。"
	notify(relative + " 门外左侧有收音机；E 开门，Shift 可以奔跑。", 7.0)

func distract_monster(pos: Vector2) -> void:
	$Monster.distraction_x = pos.x
	$Monster.distraction_left = 8.0
	notify("收音机响了。怪物会向它靠近，趁现在向右侧楼梯跑。", 7.0)

func spawn_pickup(pos: Vector2) -> void:
	var pickup: HotelInteractable = PICKUP_SCENE.instantiate()
	pickup.item_instance_id = &"crowbar_01"
	pickup.position = pos
	pickup.add_to_group("interactables")
	$Hotel.add_child(pickup)
	var visual := Polygon2D.new()
	visual.polygon = PackedVector2Array([Vector2(-25, -8), Vector2(18, -8), Vector2(26, -25), Vector2(35, -21), Vector2(23, 6), Vector2(-25, 6)])
	visual.color = Color("#e1c270")
	pickup.add_child(visual)
	var label := Label.new()
	label.text = "撬棍 · 占双手"
	label.position = Vector2(-75, -65)
	pickup.add_child(label)
	GameState.item_locations[&"crowbar_01"] = {"owner": "world", "position": pos}

func drop_carried_item() -> void:
	if not $Player/Inventory.has_item(&"crowbar_01"):
		notify("手里没有可放下的东西。")
		return
	$Player/Inventory.remove_item(&"crowbar_01")
	spawn_pickup($Player.global_position + Vector2(40, 0))
	notify("撬棍留在地上，死亡后也不会刷新。")

func return_key_item(item_id: StringName) -> void:
	if item_id == &"crowbar_01":
		spawn_pickup(pickup_origin)

func spawn_corpse() -> void:
	var corpse: HotelInteractable = CORPSE_SCENE.instantiate()
	corpse.position = GameState.corpse_data.position
	corpse.item_ids.assign(GameState.corpse_data.items)
	corpse.whisper = GameState.corpse_data.whisper
	corpse.add_to_group("interactables")
	$CorpseContainer.add_child(corpse)
	var visual := Polygon2D.new()
	visual.polygon = PackedVector2Array([Vector2(-32, 10), Vector2(30, 10), Vector2(30, 27), Vector2(-32, 27)])
	visual.color = Color("#9c7b9c")
	corpse.add_child(visual)
	var label := Label.new()
	label.text = "上一轮的自己 [E]"
	label.position = Vector2(-80, -55)
	corpse.add_child(label)

func try_exit() -> void:
	if not $Player/Inventory.has_item(&"crowbar_01"):
		notify("出口锁住了。撬棍还在 403、地上，或者上一轮的尸体上。")
		return
	if not GameState.get_flag(&"power_off"):
		notify("门后传来急促的脚步声。先去三楼关闭电闸，才能安全撬门。")
		return
	exit_working = true

func _process(delta: float) -> void:
	if not exit_working or busy or won:
		return
	if not Input.is_physical_key_pressed(KEY_E) or $Player.global_position.distance_to(exit_action.global_position) > 95.0:
		exit_working = false
		exit_progress = 0.0
		$HUD/InteractionProgress.hide()
		return
	advance_exit(delta)

func advance_exit(delta: float) -> void:
	exit_progress = minf(exit_progress + delta, 3.0)
	$HUD/InteractionProgress.show()
	$HUD/InteractionProgress.value = exit_progress / 3.0 * 100.0
	if exit_progress >= 3.0:
		finish_prototype()

func finish_prototype() -> void:
	won = true
	$Player.input_locked = true
	$HUD/InteractionProgress.hide()
	$HUD.show_prompt("")
	$HUD/Ending.show()
	$HUD/Ending/Text.text = "门终于开了。\n\n门后的你，早已等了很久。\nBP 机上只有一句话：\n「这是第 %d 次。」\n\n原型完成：世界记住了你的选择。\n按 R 重新开始。" % GameState.loop_count

func restart_run() -> void:
	if busy:
		return
	GameState.reset_run()
	get_tree().reload_current_scene()
