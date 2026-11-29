extends SceneTree
## 使用实际主场景和输入事件验证核心闭环。
var game: Node
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, description: String) -> void:
	if condition:
		print("PASS: ", description)
	else:
		failures.append(description)
		push_error("FAIL: " + description)

func wait_seconds(seconds: float = 0.12) -> void:
	await create_timer(seconds).timeout

func key_event(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)

func tap_e() -> void:
	key_event(KEY_E, true)
	await process_frame
	key_event(KEY_E, false)
	await wait_seconds(0.4)

func go_to_action(action_name: String) -> void:
	game.get_node("Player").global_position = game.actions[action_name].global_position
	await wait_seconds(0.05)
	await tap_e()

func walk_to_x(destination: float) -> void:
	var player: Node = game.get_node("Player")
	var move_key: Key = KEY_D if destination > player.global_position.x else KEY_A
	# 使用普通步行验证路线，不依赖玩家知道 Shift 奔跑。
	key_event(move_key, true)
	var elapsed := 0.0
	while absf(player.global_position.x - destination) > 12.0 and elapsed < 8.0 and not game.busy:
		await wait_seconds(0.02)
		elapsed += 0.02
	key_event(move_key, false)
	key_event(KEY_SHIFT, false)
	await wait_seconds(0.05)
	check(absf(player.global_position.x - destination) < 20.0, "真实步行抵达 X=%d" % int(destination))

func run() -> void:
	game = load("res://Scenes/Main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await wait_seconds()
	var state: Node = root.get_node("GameState")
	var player: Node = game.get_node("Player")
	var inventory: Node = player.get_node("Inventory")
	var room: Node = game.get_node("Hotel/Floor4/Rooms/Room403")
	check(game.zone == &"room403", "开局区域是 403 室内")
	check(player.global_position.distance_to(room.get_node("SpawnPoints/PlayerSpawn").global_position) < 4.0, "开局实际坐标是 403 床边出生点")
	check(player.get_node("Camera2D").limit_left == int(room.global_position.x), "开局镜头边界在 403")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var capture_path := OS.get_environment("TEMP").path_join("loop-prototype403.png")
		root.get_texture().get_image().save_png(capture_path)
		print("CAPTURE: ", capture_path)
	var start_x: float = player.position.x
	key_event(KEY_D, true)
	await wait_seconds(0.3)
	key_event(KEY_D, false)
	check(player.position.x > start_x + 25.0, "D 键驱动真实角色移动")
	player.global_position = game.pickup_origin
	await wait_seconds()
	await tap_e()
	check(inventory.unique_items().size() == 1 and inventory.slots[0] == inventory.slots[1], "E 拾取撬棍，占双手但只有一个实例")
	game.drop_carried_item()
	await wait_seconds()
	check(not inventory.has_item(&"crowbar_01"), "丢弃清空双手")
	player.global_position += Vector2(40, 0)
	await tap_e()
	check(inventory.has_item(&"crowbar_01"), "地面物品可重新拾取")
	await go_to_action("ReturnRoom403")
	check(game.zone == &"floor4", "403 房门可通向四楼走廊")
	check(state.get_flag(&"door_room403"), "开门记录写入世界状态")
	game.get_node("Monster").attack_grace = 0.0
	game.get_node("Monster").global_position.x = player.global_position.x
	await wait_seconds(3.0)
	check(state.loop_count == 2 and game.zone == &"room403", "怪物接触造成死亡，下一轮回到 403")
	check(player.global_position.distance_to(room.get_node("SpawnPoints/PlayerSpawn").global_position) < 4.0, "死亡重生仍在 403 室内出生点")
	check(inventory.unique_items().is_empty(), "死亡后玩家空手")
	check(game.get_node("CorpseContainer").get_child_count() == 1, "死亡现场只有一具尸体")
	check(game.get_node("CorpseContainer").get_child(0).item_ids.size() == 1, "尸体继承唯一撬棍，没有因双手占位复制")
	check(state.get_flag(&"door_room403") and not state.memories.is_empty(), "开门状态及死亡记忆跨循环保留")
	# 不取第一具尸体就再死，验证关键道具回溯与单尸体规则。
	game.get_node("LoopController").die("测试连续死亡", "旧尸体消失，但关键物品不会永久丢失。")
	await wait_seconds(0.85)
	check(game.get_node("CorpseContainer").get_child_count() == 1, "第二次死亡替换旧尸体")
	check(state.item_locations[&"crowbar_01"] is Dictionary, "未搜尸又死亡时，关键道具返回原位置")
	player.global_position = game.pickup_origin
	await tap_e()
	check(inventory.has_item(&"crowbar_01"), "回溯后的关键物品可以取回")
	# 在走廊留下带工具的尸体，再实际搜尸。
	await game.travel_to(Vector2(800, 510), game.floor_bounds(4), &"floor4", "4F")
	game.get_node("Monster").attack_grace = 0.0
	game.get_node("Monster").global_position.x = player.global_position.x
	await wait_seconds(3.0)
	check(game.zone == &"room403", "再次遇敌仍回到 403")
	await game.travel_to(Vector2(85, 510), game.floor_bounds(4), &"floor4", "4F")
	await tap_e()
	check(game.get_node("Monster").distraction_left > 6.0, "E 启动收音机，怪物调查声源")
	player.global_position = game.get_node("CorpseContainer").get_child(0).global_position
	await tap_e()
	check(inventory.has_item(&"crowbar_01") and game.get_node("CorpseContainer").get_child(0).item_ids.is_empty(), "E 搜尸把物品转回玩家，尸体不再持有")
	await go_to_action("Stairs4To3")
	check(game.zone == &"floor3", "四楼楼梯通向三楼")
	await go_to_action("Stairs3To2")
	check(game.zone == &"floor2", "三楼楼梯通向二楼")
	game.try_exit()
	check(not game.exit_working, "未关电闸不能直接绕过目标通关")
	await go_to_action("Stairs2To3")
	await go_to_action("PowerSwitch")
	check(state.get_flag(&"power_off"), "E 关闭电闸写入持久化状态")
	game.get_node("LoopController").die("测试持久化", "电闸不会重置。")
	await wait_seconds(0.85)
	check(game.zone == &"room403" and state.get_flag(&"power_off"), "死亡回 403，电闸仍保持关闭")
	check(not game.get_node("Monster").visible, "重生不会恢复已退场的怪物")
	var corpse: Node = game.get_node("CorpseContainer").get_child(0)
	await game.travel_to(corpse.global_position, game.floor_bounds(3), &"floor3", "3F")
	await tap_e()
	check(inventory.has_item(&"crowbar_01"), "尸体与电闸重叠时，优先搜索有物品的尸体")
	await go_to_action("Stairs3To2")
	player.global_position = game.exit_action.global_position
	await wait_seconds()
	key_event(KEY_E, true)
	await wait_seconds(3.4)
	key_event(KEY_E, false)
	check(game.won and game.get_node("HUD/Ending").visible, "按住 E 完成读条，出现原型结尾")
	key_event(KEY_R, true)
	await process_frame
	key_event(KEY_R, false)
	await wait_seconds(0.3)
	game = current_scene
	check(game.zone == &"room403" and state.loop_count == 1 and state.flags.is_empty(), "R 重开整局回到干净的 403 初始状态")
	# 完整通关路线：不再修改角色坐标，仅注入正常移动与交互按键。
	await walk_to_x(game.pickup_origin.x)
	await tap_e()
	await walk_to_x(game.actions["ReturnRoom403"].global_position.x)
	await tap_e()
	await walk_to_x(game.actions["Stairs4To3"].global_position.x)
	await tap_e()
	check(game.zone == &"floor3" and state.loop_count == 1, "正常移动能躲过怪物并抵达三楼，无需强制死亡")
	await walk_to_x(game.actions["PowerSwitch"].global_position.x)
	await tap_e()
	await walk_to_x(game.actions["Stairs3To2"].global_position.x)
	await tap_e()
	await walk_to_x(game.exit_action.global_position.x)
	key_event(KEY_E, true)
	await wait_seconds(3.4)
	key_event(KEY_E, false)
	check(game.won, "只使用正常移动和 E 交互，从 403 走到完整结尾")
	print("PROTOTYPE RESULT: ", "PASS" if failures.is_empty() else "FAIL", " (", failures.size(), " failures)")
	quit(0 if failures.is_empty() else 1)
