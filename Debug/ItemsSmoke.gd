extends SceneTree

## 系统 4 集成验收：真实输入、暂停、拖拽、唯一实例、跨房间归属、门禁与灯光。
var failures: int = 0
var checks: int = 0
var main: Node
var items: Node
var inventory: Node
var world: Node
var interaction: Node
var bag: CanvasLayer
var player: CharacterBody2D
var lamp: Node2D

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1280, 720)
	main = load("res://Scenes/Main.tscn").instantiate()
	main.monster_enabled = false
	main.persistence_enabled = false
	main.mechanisms_enabled = false
	root.add_child(main)
	main.get_node("DebugControls").enabled = true
	items = main.get_node("ItemWorldController")
	inventory = main.get_node("Inventory")
	world = main.get_node("WorldController")
	interaction = main.get_node("InteractionController")
	bag = main.get_node("InventoryWindow")
	player = main.get_node("Player")
	lamp = main.get_node("FlashlightController")
	await frames(8)
	check(items.has_record(&"pager") and items.has_record(&"card_402"), "第一周目BP机与房卡默认随身，不占四格")
	items.transfer_records_to_corpse(&"regression_corpse")
	check(items.instances.size() == 8 and inventory.slots == [&"", &"", &"", &""], "登记八件独立实例，初始背包为空")
	check(not interaction.try_interact(pickup(&"flashlight_403")), "不能远程拾取")
	await collect(&"flashlight_403")
	check(inventory.slots[0] == &"flashlight_403" and count_world(&"flashlight_403") == 0, "小物品优先进左口袋，地面实例移除")
	await tap(KEY_F)
	check(items.instances[&"flashlight_403"].enabled and lamp.mode == &"pocket", "F 在口袋内开启照明")
	check(lamp.direction == Vector2(player.facing_direction, 0), "口袋光束固定水平")
	await drag(bag.quick_slots[0], bag.quick_slots[3])
	check(inventory.slots[3] == &"flashlight_403" and player.control_enabled and not paused, "无需Tab即可在常驻底栏拖拽整理，松手恢复控制")
	await drag(bag.quick_slots[3], bag.quick_slots[0])
	await capture("persistent-slots")
	var cancel_start: Vector2 = bag.quick_slots[0].get_global_rect().get_center()
	motion(cancel_start)
	mouse(cancel_start, true)
	await frames(2)
	motion(cancel_start + Vector2(30, -30), Vector2(30, -30), true)
	await frames(3)
	check(bag.dragging and not player.control_enabled and interaction.current_target == null, "常驻拖拽期间锁定角色和世界目标")
	await tap(KEY_E)
	await tap(KEY_ESCAPE)
	mouse(cancel_start, false)
	await frames(3)
	check(not bag.dragging and player.control_enabled and inventory.slots[0] == &"flashlight_403" and count_world(&"flashlight_403") == 0, "Esc取消常驻拖拽不丢物且恢复操作")
	await tap(KEY_TAB, true)
	check(not paused and not bag.opened, "忽略 Tab 重复事件")
	await tap(KEY_TAB)
	check(paused and bag.opened and not player.control_enabled, "Tab 打开背包并暂停世界")
	var position_before := player.position
	Input.action_press("move_right")
	await frames(12)
	Input.action_release("move_right")
	check(player.position == position_before, "暂停期间玩家位置不变")
	var timer := main.get_node("HUD/Notice/Timer") as Timer
	var time_before := timer.time_left
	await frames(10)
	check(is_equal_approx(timer.time_left, time_before), "背包暂停同时冻结世界计时器")
	await tap(KEY_E)
	await tap(KEY_R)
	await tap(KEY_F7)
	check(bag.opened and not world.transitioning and interaction.current_target == null, "背包内 E/R/F7 不操作世界")
	check(not items.pick_up(pickup(&"alarm_403"), interaction), "暂停期间拒绝世界拾取请求")
	check(not world.request_travel(world.current_room.get_node("Passages/ToCorridor")), "暂停期间拒绝通行请求")
	await drag(bag.slots[0], bag.slots[1])
	check(inventory.slots[1] == &"flashlight_403" and inventory.slots[0].is_empty(), "暂停中真实鼠标拖拽移到左手")
	check(items.instances[&"flashlight_403"].enabled, "移槽保留手电开关")
	var definition: HotelItemDefinition = items.definition_for(&"flashlight_403")
	var test_texture := GradientTexture2D.new()
	definition.preview_texture = test_texture
	bag.refresh()
	check(bag.preview.texture == test_texture, "物品Resource贴图配置可显示在预留区域")
	definition.preview_texture = null
	bag.refresh()
	await capture("inventory-hand")
	await click(bag.tabs[1])
	check(bag.detail_title.text == "尚未获得房卡" and bag.preview.texture == null, "空房卡页保留贴图和简介区域")
	await capture("cards-empty")
	await click(bag.tabs[0])
	await tap(KEY_ESCAPE)
	check(not paused and not bag.opened and player.control_enabled, "Esc 关闭背包恢复游戏")
	motion(Vector2(980, 220))
	await frames(3)
	check(lamp.mode == &"hand" and lamp.direction == Vector2(player.facing_direction, 0), "手持固定朝前，鼠标不改变光照方向")
	await capture("flashlight-hand")
	await collect(&"case_403")
	check(inventory.find_slot(&"case_403") < 0 and count_world(&"case_403") == 1, "一只手占用时大物品拾取失败并保留原物")
	check("腾空双手" in main.get_node("HUD/Notice").text, "明确提示请先腾空双手")
	await tap(KEY_TAB)
	await drag(bag.slots[1], bag.slots[0])
	await tap(KEY_TAB)
	await frames(2)
	check(lamp.mode == &"pocket" and lamp.direction.y == 0 and items.instances[&"flashlight_403"].enabled, "手电收入口袋继续水平照明")
	motion(Vector2(300, 100))
	await frames(3)
	check(lamp.direction == Vector2(player.facing_direction, 0), "口袋照明不跟随鼠标")
	Input.action_press("move_left")
	await frames(4)
	Input.action_release("move_left")
	await frames(2)
	check(lamp.direction == Vector2.LEFT, "玩家转向左侧时口袋照明随朝向翻转")
	await tap(KEY_F)
	check(lamp.mode == &"off" and not lamp.lamp.visible, "F 关闭光束")
	await tap(KEY_F)
	await capture("flashlight-pocket")
	await collect(&"case_403")
	check(inventory.slots[1] == &"case_403" and inventory.slots[2] == &"case_403", "腾空双手后同一大物品占连续两格")
	check(count_world(&"case_403") == 0 and items.instances[&"case_403"].owner == &"inventory", "大物品唯一归属在背包")
	await tap(KEY_TAB)
	var original_slots: Array = inventory.slots.duplicate()
	await drag(bag.slots[2], bag.slots[3])
	check(inventory.slots == original_slots and "口袋" in bag.notice.text, "从右半格拖动大物品进空口袋被拒，完整保留两手")
	await drag(bag.slots[0], bag.slots[2])
	check(inventory.slots == original_slots and "双手物品" in bag.notice.text, "小物品不能交换到双手物品的一半")
	await capture("inventory-two-hands")
	await tap(KEY_TAB)
	await drag_to(bag.quick_slots[2], Vector2(1100, 400))
	await tap(KEY_TAB)
	check(inventory.slots[1].is_empty() and inventory.slots[2].is_empty(), "常驻底栏拖出右半格丢弃一次清除双手占用")
	check(count_world(&"case_403") == 1, "双手物品只丢出一个实例")
	await tap(KEY_TAB)
	await collect(&"alarm_403")
	await collect(&"cloth_a")
	await collect(&"cloth_b")
	check(inventory.slots == [&"flashlight_403", &"cloth_a", &"cloth_b", &"alarm_403"], "两件同类布条独立占格，不堆叠")
	await collect(&"case_403")
	check(inventory.slots[1] == &"cloth_a" and items.instances[&"case_403"].owner == &"world", "满背包拾取失败不吞物或自动整理")
	check(items.recover_records_from_corpse(&"regression_corpse") == 2, "尸体接口取回BP机和房卡")
	check(items.has_record(&"card_402") and inventory.find_slot(&"initial_card_402") < 0, "四格全满仍可收集不占格房卡")
	await tap(KEY_TAB)
	await click(bag.tabs[1])
	await click(bag.records.get_child(1))
	check("402" in bag.detail_title.text and "402" in bag.details.text, "房卡分页显示所选卡片简介")
	await capture("cards-collected")
	await click(bag.tabs[0])
	await tap(KEY_TAB)
	await tap(KEY_TAB)
	await drag(bag.slots[0], bag.slots[3])
	check(inventory.slots[0] == &"alarm_403" and inventory.slots[3] == &"flashlight_403", "小物品可拖拽交换，灯仍保留")
	var before_cancel: Array = inventory.slots.duplicate()
	await drag_to(bag.slots[0], Vector2(30, 650))
	check(inventory.slots == before_cancel and count_world(&"alarm_403") == 0, "无效落点取消拖拽，不隐式丢弃")
	await tap(KEY_TAB)
	await travel("ToCorridor")
	check(world.current_room.room_id == &"corridor_4" and inventory.slots == before_cancel, "换房保留背包与手电状态")
	# 暂时移除卡记录验证门禁失败；测试后还原，不改变实例归属。
	items.state.item_records.erase(&"card_402")
	await near(world.current_room.get_node("Passages/To402").global_position)
	await tap(KEY_E)
	check(not world.transitioning and world.current_room.room_id == &"corridor_4", "无房卡无法进入实际402测试门")
	check("房卡" in main.get_node("HUD/Notice").text, "门禁提供缺少房卡提示")
	items.state.item_records[&"card_402"] = "402 测试房卡"
	await tap(KEY_TAB)
	await tap(KEY_TAB)
	await drag_to(bag.quick_slots[0], Vector2(1100, 400))
	await tap(KEY_TAB)
	var drop_position: Vector2 = items.instances[&"alarm_403"].position
	check(items.instances[&"alarm_403"].room_id == &"corridor_4" and count_world(&"alarm_403") == 1, "常驻底栏丢弃记录当前区域和位置")
	await tap(KEY_TAB)
	await travel("To403")
	check(count_world(&"flashlight_403") == 0 and count_world(&"alarm_403") == 0, "返回来源房间不会重生已捡或移走物品")
	await collect(&"case_403")
	check(items.instances[&"case_403"].owner == &"world", "口袋空位不能替代被占用的双手")
	var desk: Node = world.current_room.get_node("Contents/DeskNote")
	await near(desk.global_position)
	await tap(KEY_E)
	check(interaction.reading, "原有 E 阅读仍可用")
	var reading_window := main.get_node("HUD/ReadingWindow") as CanvasLayer
	check(reading_window.layer > bag.layer and reading_window.layer < main.get_node("HUD/Transition").layer, "阅读模态层覆盖物品栏，转场层仍在最上方")
	var slots_before_reading: Array = inventory.slots.duplicate()
	var selection_before_reading: StringName = bag.selected_id
	await click(bag.quick_slots[1])
	check(bag.selected_id == selection_before_reading, "阅读遮罩拦截底栏点击，不改变选中物品")
	await drag_to(bag.quick_slots[2], Vector2(1100, 650))
	check(not bag.dragging and inventory.slots == slots_before_reading and interaction.reading, "阅读遮罩拦截底栏拖拽，不整理或丢弃物品")
	await capture("reading-modal-layer")
	await tap(KEY_TAB)
	check(interaction.reading and not bag.opened and paused, "阅读已暂停，Tab不叠加背包或解除暂停")
	await tap(KEY_ESCAPE)
	await tap(KEY_TAB)
	check(bag.notes.get_child_count() == 1 and bag.records.get_child_count() == 2, "背包内显示调查笔记和房卡记录")
	await click(bag.tabs[2])
	await click(bag.notes.get_child(0))
	check("你在书桌" in bag.note_body.text and not interaction.reading, "点击笔记回看全文，不再打开世界阅读")
	await capture("inventory-notes")
	await tap(KEY_TAB)
	await travel("ToCorridor")
	check(count_world(&"alarm_403") == 1 and pickup(&"alarm_403").position == drop_position, "重进走廊恢复唯一丢弃实例和准确位置")
	await travel("To402")
	check(world.current_room.room_id == &"room_402" and items.has_record(&"card_402"), "房卡实际解锁进入402，记录保留")
	check(items.state.get_passage_state(&"door_402") == 0, "解锁结果写入共享门状态")
	await travel("ToCorridor")
	await travel("To402")
	check(world.current_room.room_id == &"room_402", "往返后两端门保持解锁")
	var cloth_owner: StringName = items.instances[&"cloth_a"].owner
	items.return_confirmed_items_to_403()
	check(items.instances[&"flashlight_403"].room_id == &"room_403" and items.instances[&"alarm_403"].room_id == &"room_403", "回位接口让手电和闹钟返回403")
	check(items.instances[&"cloth_a"].owner == cloth_owner and items.has_record(&"card_402"), "回位接口不擅自重置其他物品和房卡")
	await travel("ToCorridor")
	check(count_world(&"alarm_403") == 0, "回位后原丢弃区域不会残留闹钟")
	await travel("To403")
	check(count_world(&"flashlight_403") == 1 and count_world(&"alarm_403") == 1, "回位403各生成一个实例")
	check(pickup(&"flashlight_403").position == items.instances[&"flashlight_403"].origin_position, "手电回到来源落点")
	check(items.state.item_slots == inventory.slots, "GameState槽位记录始终同步")
	player.set_control_enabled(false)
	await tap(KEY_TAB)
	check(not bag.opened and not player.control_enabled, "已有操作锁时不能通过背包解除")
	player.set_control_enabled(true)
	print("ITEMS_SMOKE: %s (%d checks)" % ["PASS" if failures == 0 else "FAIL", checks])
	quit(0 if failures == 0 else 1)

func pickup(id: StringName) -> HotelInteractable:
	for child in world.current_room.get_node("Contents").get_children():
		if "instance_id" in child and child.instance_id == id and not child.is_queued_for_deletion():
			return child
	return null

func count_world(id: StringName) -> int:
	var count := 0
	for child in world.current_room.get_node("Contents").get_children():
		if "instance_id" in child and child.instance_id == id and not child.is_queued_for_deletion():
			count += 1
	return count

func collect(id: StringName) -> void:
	var node := pickup(id)
	if node == null:
		check(false, "测试物品存在：%s" % id)
		return
	await near(node.global_position)
	interaction._select(node)
	await tap(KEY_E)

func travel(passage_name: String) -> void:
	var passage: Node = world.current_room.get_node("Passages/" + passage_name)
	await near(passage.global_position)
	interaction._select(passage)
	await tap(KEY_E)
	for frame in range(160):
		if not world.transitioning:
			await frames(4)
			return
		await frames(1)
	check(false, "转场正常结束")

func near(point: Vector2) -> void:
	player.place_in_room(point, world.current_room.get_camera_bounds())
	await frames(5)

func tap(key: Key, echo: bool = false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = true
	event.echo = echo
	Input.parse_input_event(event)
	await frames(2)
	event = InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = false
	Input.parse_input_event(event)
	await frames(2)

func motion(point: Vector2, relative: Vector2 = Vector2.ZERO, dragging: bool = false) -> void:
	if DisplayServer.get_name() != "headless":
		root.warp_mouse(point)
	var event := InputEventMouseMotion.new()
	event.position = point
	event.global_position = point
	event.relative = relative
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if dragging else 0
	Input.parse_input_event(event)

func mouse(point: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	Input.parse_input_event(event)

func click(button: Control) -> void:
	var point := button.get_global_rect().get_center()
	motion(point)
	mouse(point, true)
	await frames(2)
	mouse(point, false)
	await frames(3)

func drag(source: Control, target: Control) -> void:
	await drag_to(source, target.get_global_rect().get_center())

func drag_to(source: Control, end: Vector2) -> void:
	var start := source.get_global_rect().get_center()
	motion(start)
	await frames(2)
	mouse(start, true)
	await frames(2)
	motion(start + Vector2(24, 0), Vector2(24, 0), true)
	await frames(2)
	motion(end, end - start - Vector2(24, 0), true)
	await frames(2)
	mouse(end, false)
	await frames(4)

func frames(count: int) -> void:
	for frame in range(count):
		await physics_frame
		await process_frame

func capture(label: String) -> void:
	if "--capture-items-test" not in OS.get_cmdline_user_args():
		return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png("res://.godot/items-%s.png" % label) == OK, "保存截图 " + label)

func check(condition: bool, message: String) -> void:
	checks += 1
	if condition:
		print("PASS: ", message)
	else:
		failures += 1
		push_error("FAIL: " + message)
