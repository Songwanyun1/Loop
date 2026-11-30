extends SceneTree
## 真实按键与 UI 信号跑通材料、合成、陷阱和出口；全程不改角色坐标。
var game: Node
var failures: Array[String] = []
var captures: bool = false

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, label: String) -> void:
	print("PASS: " if condition else "FAIL: ", label)
	if not condition:
		failures.append(label)

func wait_seconds(seconds: float = 0.1) -> void:
	await create_timer(seconds).timeout

func key_event(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)

func tap(key: Key = KEY_E) -> void:
	key_event(key, true)
	await process_frame
	key_event(key, false)
	await wait_seconds(0.35)

func walk_to_x(destination: float) -> void:
	var player: Node = game.get_node("Player")
	var move_key: Key = KEY_D if destination > player.global_position.x else KEY_A
	key_event(move_key, true)
	var elapsed := 0.0
	while absf(player.global_position.x - destination) > 9.0 and elapsed < 25.0 and not game.busy:
		await wait_seconds(0.02)
		elapsed += 0.02
	key_event(move_key, false)
	await wait_seconds()
	check(absf(player.global_position.x - destination) < 18.0, "正常步行到 X=%d" % int(destination))

func interact_action(name: String) -> void:
	await walk_to_x(game.interaction.actions[name].global_position.x)
	await tap()

func click_button(button: Button) -> void:
	var position := button.get_global_rect().get_center()
	var event := InputEventMouseButton.new()
	event.position = position
	event.global_position = position
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	# Button rectangles use viewport coordinates. Avoid applying the window's
	# stretch transform again (headless windows may have a different aspect).
	root.push_input(event, true)
	await process_frame
	event = InputEventMouseButton.new()
	event.position = position
	event.global_position = position
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = false
	root.push_input(event, true)
	await wait_seconds()

func capture(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var path := OS.get_environment("TEMP").path_join(name + ".png")
	root.get_texture().get_image().save_png(path)
	print("CAPTURE: ", path)

func run() -> void:
	game = load("res://Scenes/Main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await wait_seconds()
	var state: Node = root.get_node("GameState")
	var player: Node = game.get_node("Player")
	var inv: Node = player.get_node("Inventory")
	var hud: Node = game.get_node("HUD")
	check(game.world.zone == &"room403", "仍从 403 房间内部出生")
	check(player.global_position.distance_to(game.get_node("Hotel/Floor4/Rooms/Room403/SpawnPoints/PlayerSpawn").global_position) < 4.0, "出生点实际在床边")
	check(game.interaction.actions.size() == 26, "所有房门、楼梯、观察、诱饵、工作台、陷阱与出口均来自静态场景")
	check(not hud.get_node("Objective").text.is_empty(), "开局立即显示完整目标")
	await capture("loop-next403")
	await walk_to_x(game.items.origins[&"cloth_01"].x)
	await tap()
	check(inv.has_item(&"cloth_01") and inv.slots[2] == &"cloth_01", "布条优先进入口袋")
	# 用真实鼠标点击交换口袋和左手，再放回。
	await click_button(hud.get_node("InventorySlots/PocketA"))
	await click_button(hud.get_node("InventorySlots/LeftHand"))
	check(inv.slots[0] == &"cloth_01" and inv.slots[2] == &"", "点击背包两个格子完成口袋到手的交换")
	await click_button(hud.get_node("InventorySlots/LeftHand"))
	await click_button(hud.get_node("InventorySlots/PocketA"))
	check(inv.slots[2] == &"cloth_01", "小件可以放回口袋")
	await interact_action("ReturnRoom403")
	await interact_action("Stairs4To3")
	check(game.world.zone == &"floor3" and state.loop_count == 1, "普通步行可避开宽松怪物到三楼")
	await interact_action("EnterStaffRoom")
	await walk_to_x(game.items.origins[&"knife_01"].x)
	await tap()
	check(inv.has_item(&"knife_01"), "员工间拾取小刀")
	await interact_action("ReturnStaffRoom")
	await interact_action("EnterCleaningRoom")
	await walk_to_x(game.items.origins[&"rod_01"].x)
	await tap()
	check(inv.has_item(&"rod_01") and inv.slots[0] == inv.slots[1] and inv.unique_items().size() == 3, "两小件和长杆正好占四格，大件没有复制")
	await interact_action("ReturnCleaningRoom")
	await interact_action("Workbench")
	check(game.hud.menu_open and is_instance_valid(game.crafting.active_workbench), "E 打开工作台")
	await capture("loop-next-workbench")
	var before: Array = inv.slots.duplicate()
	await click_button(hud.get_node("Menu/Recipes/Spear"))
	check(inv.slots == before, "缺少绑刀时不能直接合成长矛，材料不丢失")
	await click_button(hud.get_node("Menu/Recipes/BoundKnife"))
	check(inv.has_item(&"boundknife_01") and not inv.has_item(&"cloth_01") and not inv.has_item(&"knife_01"), "真实按钮合成绑刀并消耗两种材料")
	await click_button(hud.get_node("Menu/Recipes/Spear"))
	check(inv.unique_items() == [&"spear_01"] and inv.slots[0] == inv.slots[1], "真实按钮合成长矛，仍只有一个大件实例")
	check(state.item_locations[&"rod_01"].owner == "consumed" and state.item_locations[&"boundknife_01"].owner == "consumed", "材料进入已消耗状态")
	await tap(KEY_ESCAPE)
	check(not game.hud.menu_open and not player.input_locked, "Esc 关闭工作台并恢复操作")
	await interact_action("SpearTrap")
	check(state.get_flag(&"spear_installed") and not inv.has_item(&"spear_01"), "安装长矛到静态底座，背包移除成品")
	check(game.mechanisms.trap_action.get_node("Spear").visible, "底座显示长矛")
	await interact_action("Radio3")
	check(game.get_node("Monster").charge_pending and game.get_node("Monster").current_zone == &"floor3", "收音机让怪物从三楼右侧出现并准备冲锋")
	await wait_seconds(4.0)
	check(game.mechanisms.safe_time > 50.0 and not game.get_node("Monster").visible, "真正的冲锋经过长矛后被截住，获得限时安全窗口")
	await capture("loop-next-trap")
	await interact_action("EnterStaffRoom")
	await walk_to_x(game.items.origins[&"crowbar_01"].x)
	await tap()
	check(inv.has_item(&"crowbar_01"), "双手腾空后到员工间取撬棍")
	await interact_action("ReturnStaffRoom")
	await interact_action("Stairs3To2")
	await walk_to_x(game.mechanisms.exit_action.global_position.x)
	key_event(KEY_E, true)
	await wait_seconds(3.4)
	key_event(KEY_E, false)
	check(game.mechanisms.won and hud.get_node("Ending").visible, "纯按键和鼠标操作从 403 完成正式长矛路线并通关")
	check(state.loop_count == 1, "没有强制死亡即可完成路线")
	await capture("loop-next-ending")
	await tap(KEY_R)
	game = current_scene
	check(game.world.zone == &"room403" and state.flags.is_empty() and game.mechanisms.safe_time == 0.0, "R 清除所有机关状态并在 403 重开")
	print("FORMAL LOOP RESULT: ", "PASS" if failures.is_empty() else "FAIL", " (", failures.size(), " failures)")
	quit(0 if failures.is_empty() else 1)
