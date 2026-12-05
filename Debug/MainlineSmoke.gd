extends "res://Debug/ItemsCompleteSmoke.gd"

## 系统7完整主线，保留真实UI输入及隔离存档。
var mainline: Node
var view: CanvasLayer
var loop: Node
var state: Node
var sounds: Array = []

func _run() -> void:
	root.size = Vector2i(1280, 720)
	main = load("res://Scenes/Main.tscn").instantiate()
	main.monster_enabled = "--with-monster" in OS.get_cmdline_user_args()
	main.persistence_enabled = false
	main.mechanisms_enabled = true
	root.add_child(main)
	items = main.get_node("ItemWorldController")
	inventory = main.get_node("Inventory")
	world = main.get_node("WorldController")
	interaction = main.get_node("InteractionController")
	bag = main.get_node("InventoryWindow")
	player = main.get_node("Player")
	use_controller = main.get_node("ItemUseController")
	loop = main.get_node("LoopController")
	state = loop.state
	mainline = main.get_node("MainlineController")
	view = main.get_node("PuzzleWindow")
	loop.saves.path = "user://mainline_smoke.json"
	items.noise_emitted.connect(func(room, point, _strength, kind):
		if kind == &"alarm": sounds.append({"room": room, "point": point}))
	await frames(8)
	if "--restart-read" in OS.get_cmdline_user_args():
		check(loop.load_game(), "独立进程读取已逃离存档")
		await frames(6)
		check(mainline.solved(&"photo_402") and mainline.solved(&"cabinet_staff") and mainline.solved(&"record_2f") and view.mode == "ending", "独立进程三题、证据和结局保持")
		print("MAINLINE_RESTART: %s" % ("PASS" if failures == 0 else "FAIL"))
		quit(0 if failures == 0 else 1)
		return
	state.random_results.registration_day = 7
	state.random_results.bp_number = 4
	# 强制覆盖最容易产生可达性问题的清洁间路线；其余16点也逐一真实调查。
	state.random_results.candidate = 12
	state.random_results.room_id = "cleaning_room"
	state.random_results.furniture_index = 0
	var original_random: Dictionary = state.random_results.duplicate(true)
	check(state.has_evidence(&"mainline_goal"), "J笔记具备当前主线目标")
	await use_point(&"peek")
	check(view.mode == "peek" and not paused and not player.control_enabled, "猫眼锁输入而世界不暂停")
	var time: float = state.total_seconds
	await frames(18)
	check(state.total_seconds > time and is_instance_valid(view.peek_viewport), "猫眼期间真实时钟继续，显示走廊场景")
	await picture("peek")
	await tap(KEY_ESCAPE)
	check(player.control_enabled and not interaction.modal_open, "关闭猫眼恢复操作")
	await collect(&"alarm_403")
	check(loop.window.mode == "alarm" and paused and loop.window.alarm_value.value == 8, "首次拾取闹钟自动设置，默认8秒")
	await picture("alarm")
	await tap(KEY_ESCAPE)
	check(items.instances[&"alarm_403"].get("alarm_phase", "idle") == "idle", "取消设置不启动倒计时")
	await use_point(&"hole")
	var before: Dictionary = items.instances.duplicate(true)
	check(not mainline.transfer_item(&"alarm_403").is_empty() and items.instances == before, "未定时闹钟不能塞入洞且归属不变")
	view._set_alarm()
	check(loop.window.mode == "alarm" and not view.mode == "hole", "传物窗口可进入闹钟设置")
	loop.window.alarm_value.value = 8
	await tap(KEY_ENTER)
	check(not paused and items.instances[&"alarm_403"].alarm_phase == "countdown", "回车确认开始倒计时")
	loop.clock.set_physics_process(false)
	await use_point(&"hole")
	var remaining: float = items.instances[&"alarm_403"].alarm_left
	check(mainline.transfer_item(&"alarm_403").is_empty(), "真实传物口送出已定时闹钟")
	check(items.instances[&"alarm_403"].owner == &"world" and items.instances[&"alarm_403"].room_id == &"room_405" and items.instances[&"alarm_403"].alarm_left == remaining, "同一实例抵达405且保留计时")
	var beam := give(&"beam")
	check(not mainline.transfer_item(beam).is_empty(), "传物口拒绝大件")
	await picture("hole")
	await tap(KEY_ESCAPE)
	clear_inventory()
	loop.clock.advance(remaining)
	await frames(2)
	check(items.instances[&"alarm_403"].alarm_phase == "ringing" and not sounds.is_empty() and sounds.back().room == &"room_405", "405未加载也响铃并提供真实房间声源")
	check(mainline.audio.playing and mainline.audio.volume_db < -9, "403能听到隔壁较弱的实际铃声")
	loop.clock.advance(20)
	await frames(2)
	check(not mainline.audio.playing and items.instances[&"alarm_403"].alarm_phase == "idle", "20秒后停止声音")
	await travel("ToCorridor")
	await travel("To402")
	check(world.current_room.room_id == &"room_402", "通过真实房卡通行进入402")
	await use_point(&"photo")
	check(not mainline.photo.submit().is_empty() and not mainline.solved(&"photo_402"), "未观察底框不能蒙对提交")
	await tap(KEY_ESCAPE)
	await use_point(&"frame_clue")
	check(interaction.reading and state.has_evidence(&"photo_frame_clue"), "实际观察底框，记录前置证据")
	await tap(KEY_ESCAPE)
	for id in [&"photo_curtain_402", &"photo_clock_402", &"photo_door_402"]:
		await collect(id)
	check(inventory.slots.count(&"") == 1, "三片实物可携带且不复制成六件")
	await use_point(&"photo")
	check(view.sources.size() == 6 and paused, "照片窗口提供三种碎片的正倒六图，暂停世界")
	await click(view.sources[2])
	await click(view.fragment_slots[0])
	before = items.instances.duplicate(true)
	await tap(KEY_ENTER)
	check(not mainline.solved(&"photo_402") and items.instances == before, "倒片或缺片提交失败不扣材料")
	check(loop.save_now(), "照片部分摆放可存档")
	check(loop.load_game(), "读取部分拼图")
	await frames(5)
	await use_point(&"photo")
	check(int(mainline.photo.layout()[0][0]) == 0 and mainline.photo.layout()[0][1] == true, "重读后片位及旋转保持")
	await drag(view.sources[4], view.fragment_slots[0])
	await click(view.sources[3])
	await click(view.fragment_slots[1])
	await click(view.sources[1])
	await click(view.fragment_slots[2])
	await picture("photo")
	await click(view.primary_button)
	check(mainline.solved(&"photo_402") and state.has_evidence(&"photo_result"), "真实拖放、点击提交解开照片")
	check(inventory.slots.count(&"") == 4 and items.instances[&"photo_clock_402"].owner == &"evidence", "三片安装后退出四格，留在谜题中")
	var body: String = state.evidence_content[&"photo_result"].body
	check(body.contains(mainline.room_name(state.random_results.room_id)) and not body.contains("0704"), "照片只指引房间，不泄露密码")
	await tap(KEY_ESCAPE)
	await travel("ToCorridor")
	await travel("Downstairs")
	await travel("ToStaff")
	check(world.current_room.room_id == &"staff_room", "完整路线进入员工室")
	await near(Vector2(1100, 520))
	check(not items.pick_up(pickup(&"crowbar_staff"), interaction), "未开柜不能提前取得撬棍")
	await use_point(&"cabinet")
	check(not mainline.cabinet.submit("0704").is_empty(), "猜中密码但未调查前置仍失败")
	await tap(KEY_ESCAPE)
	await use_point(&"tool_rules")
	await tap(KEY_ESCAPE)
	await collect(&"key_staff")
	inventory.move_item(inventory.find_slot(&"key_staff"), 1)
	await travel("ToCorridor")
	await travel("ToCleaning")
	check(world.current_room.room_id == &"cleaning_room", "照片指向清洁间时可取钥匙走真实门禁到达")
	var original_point := search_point(12)
	await near(original_point.global_position)
	interaction._select(original_point)
	await tap(KEY_E)
	check(state.has_evidence(&"registry_note"), "在照片指引房间实际找到登记纸")
	await tap(KEY_ESCAPE)
	await travel("ToCorridor")
	await travel("ToStaff")
	inventory.move_item(inventory.find_slot(&"key_staff"), 0)
	# 遍历16个真实调查点，验证所有候选可生成、读取且不会泄露空家具证据。
	for candidate in range(16):
		var room_id: StringName = mainline.SEARCH_ROOMS[candidate / 2]
		state.random_results.candidate = candidate
		state.random_results.room_id = str(room_id)
		state.random_results.furniture_index = candidate % 2
		check(world.restore_location(room_id), "候选房间可恢复：%d" % candidate)
		await frames(4)
		var point := search_point(candidate)
		check(point != null, "候选调查物存在：%d" % candidate)
		await near(point.global_position)
		interaction._select(point)
		await tap(KEY_E)
		check(interaction.reading and state.evidence_content[&"registry_note"].body.contains("07日") and state.evidence_content[&"registry_note"].body.contains("04"), "真实调查候选取得本局数字：%d" % candidate)
		await tap(KEY_ESCAPE)
	state.random_results = original_random.duplicate(true)
	world.restore_location(&"staff_room")
	await frames(4)
	await use_point(&"cabinet")
	for key in [KEY_9, KEY_9, KEY_9, KEY_9]:
		await tap(key)
	await tap(KEY_ENTER)
	check(not mainline.solved(&"cabinet_staff"), "键盘错误密码允许重试")
	for key in [KEY_0, KEY_7, KEY_0, KEY_4]:
		await tap(key)
	await picture("cabinet")
	await tap(KEY_ENTER)
	check(mainline.solved(&"cabinet_staff") and state.has_evidence(&"cabinet_archive") and view.mode.is_empty(), "含前导0的正确密码开柜并归档")
	await collect(&"crowbar_staff")
	check(inventory.slots[1] == &"crowbar_staff" and inventory.slots[2] == &"crowbar_staff", "开柜后实际取得双手撬棍")
	await travel("ToCorridor")
	await travel("Downstairs")
	check(world.current_room.room_id == &"corridor_2", "三楼楼梯实际通到2F")
	await use_point(&"record")
	check(not mainline.record_lock.submit(["403", "20:00", "2F"]).is_empty(), "未读通道说明不能猜答案")
	await tap(KEY_ESCAPE)
	await use_point(&"exit_notice")
	await tap(KEY_ESCAPE)
	await use_point(&"record")
	check(not mainline.record_lock.submit(["303", "19:00", "4F"]).is_empty(), "记录锁错误不解锁")
	for i in range(3):
		view.record_choices[i].select([2, 2, 1][i])
	await picture("record")
	await click(view.primary_button)
	check(mainline.solved(&"record_2f"), "三项记录核对成功")
	await tap(KEY_ESCAPE)
	await use_exit(120)
	var progress: float = state.world_flags.get("exit_progress", 0)
	check(progress > 1.8 and progress < 2.2 and not mainline.escape.active, "真实长按E推进，松开中断并保留进度")
	# 主线窗口中的J入口必须关闭当前模态并正确切到笔记。
	await use_point(&"record")
	await tap(KEY_J)
	check(bag.opened and bag.page == 2 and view.mode.is_empty(), "谜题内J切到笔记，不残留双重模态")
	bag.close_inventory()
	check(loop.save_now(), "开门进度可保存")
	var bad: Dictionary = loop.snapshot().duplicate(true)
	bad.world_flags.photo_layout = [[0, false], [0, false], [-1, false]]
	check(not loop.saves.validate(bad), "重复照片归属的坏档拒绝")
	bad = loop.snapshot().duplicate(true)
	bad.world_flags.exit_progress = -1
	check(not loop.saves.validate(bad), "负开门进度坏档拒绝")
	loop.request_death(&"mainline_test")
	for i in range(120):
		await frames(1)
		if not loop.busy: break
	check(world.current_room.room_id == &"room_403" and mainline.solved(&"record_2f") and state.world_flags.exit_progress == progress, "死亡保留三题、证据与开门进度")
	check(state.random_results == original_random, "死亡不改变本局密码及藏点")
	await travel("ToCorridor")
	await travel("Downstairs")
	await travel("Downstairs")
	await near(state.corpse.position)
	check(loop.window.open_corpse() and loop.take_from_corpse(1), "死亡后实际从尸体取回撬棍")
	loop.window.close_window()
	await use_exit(510)
	check(state.world_flags.get("escaped", false) and view.mode == "ending" and paused, "完成10秒撬门进入结局")
	await picture("ending")
	check(loop.save_now(), "结局存档通过完整校验")
	check(loop.load_game(), "读取结局存档")
	await frames(6)
	check(view.mode == "ending" and paused, "读档自动恢复结局，无输入泄漏")
	check(loop.new_game(), "结局后能开始新游戏")
	await frames(6)
	check(not paused and player.control_enabled and not mainline.solved(&"photo_402") and not state.world_flags.get("escaped", false), "新局清空三题、结局与暂停锁")
	print("MAINLINE_SMOKE: %s (%d checks)" % ["PASS" if failures == 0 else "FAIL", checks])
	quit(0 if failures == 0 else 1)

func search_point(candidate: int) -> Node:
	for point in world.current_room.get_node("Contents").get_children():
		if "candidate_index" in point and point.candidate_index == candidate and not point.is_queued_for_deletion(): return point
	return null

func use_point(action: StringName) -> void:
	var point: Node = mainline.find_point(action)
	check(point != null, "实际机关存在：" + str(action))
	if point == null: return
	await near(point.global_position)
	interaction._select(point)
	await tap(KEY_E)

func use_exit(count: int) -> void:
	var point: Node = mainline.find_point(&"exit")
	await near(point.global_position)
	interaction._select(point)
	world_key(true)
	await frames(count)
	world_key(false)
	await frames(3)

func world_key(pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_E
	event.keycode = KEY_E
	event.pressed = pressed
	Input.parse_input_event(event)

func picture(label: String) -> void:
	if "--capture-mainline" not in OS.get_cmdline_user_args(): return
	await frames(3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/mainline-%s.png" % label)
