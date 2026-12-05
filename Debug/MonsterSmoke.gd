extends "res://Debug/ItemsCompleteSmoke.gd"
var monsters: Node
var loop: Node
var state: Node
var mainline: Node
var view: CanvasLayer
var steps: Array = []
var repels: Array = []
var spawned: Array = []

func _run() -> void:
	root.size = Vector2i(1280, 720)
	main = load("res://Scenes/Main.tscn").instantiate()
	main.persistence_enabled = false
	main.monster_enabled = true
	root.add_child(main)
	items = main.get_node("ItemWorldController")
	inventory = main.get_node("Inventory")
	world = main.get_node("WorldController")
	interaction = main.get_node("InteractionController")
	bag = main.get_node("InventoryWindow")
	player = main.get_node("Player")
	use_controller = main.get_node("ItemUseController")
	monsters = main.get_node("MonsterController")
	mainline = main.get_node("MainlineController")
	view = main.get_node("PuzzleWindow")
	loop = main.get_node("LoopController")
	state = loop.state
	loop.saves.path = "user://monster_smoke.json"
	player.footstep.connect(func(point, running): steps.append({"position": point, "run": running}))
	monsters.repelled.connect(func(kind): repels.append(kind))
	monsters.respawned.connect(func(room): spawned.append(room))
	await frames(8)
	if "--restart-read" in OS.get_cmdline_user_args():
		check(loop.load_game(), "独立进程恢复怪物存档")
		check(monsters.record.mode == "cooldown" and is_equal_approx(float(monsters.record.timer), 10.0), "读档保留10秒剩余冷却，不离线推进")
		print("MONSTER_RESTART: %s" % ("PASS" if failures == 0 else "FAIL"))
		quit(0 if failures == 0 else 1)
		return
	check(monsters.record.room == "corridor_4" and monsters.record.mode == "patrol", "开局怪物在403门外走廊巡逻")
	var start_x: float = monsters.record.x
	await frames(30)
	check(monsters.record.x != start_x and not monsters.actor.visible, "非当前区域继续巡逻，不在403房内显示")
	await use_point(&"peek")
	check(not paused and is_instance_valid(monsters.peek_actor) and monsters.peek_actor.visible, "猫眼投影显示真实走廊怪物，世界继续运行")
	await picture("peek")
	await tap(KEY_ESCAPE)
	# 403闹钟引怪：从墙洞到405门口再进屋，玩家不用死亡即可离开。
	await collect(&"alarm_403")
	check(loop.window.mode == "alarm", "首次拾取闹钟仍自动设置")
	loop.window.alarm_value.value = 1
	await tap(KEY_ENTER)
	await use_point(&"hole")
	check(mainline.transfer_item(&"alarm_403").is_empty(), "定时闹钟经传物口送至405")
	await tap(KEY_ESCAPE)
	await frames(90)
	check(monsters.record.mode == "investigate" and monsters.record.goal_room == "room_405", "真实跨房间闹钟声吸引走廊怪物")
	var first_entered := false
	for i in range(850):
		await frames(1)
		if monsters.record.room == "room_405":
			first_entered = true
			break
	check(first_entered, "怪物实际走到405门口并进入房间")
	await travel("ToCorridor")
	check(world.current_room.room_id == &"corridor_4" and player.injury_level == 0 and state.loop_number == 1, "闹钟引开后第一轮正常离开403，无强制死亡")
	# 控制场景状态，逐项验证实际输入和行为。
	monsters.set_physics_process(false)
	world.restore_location(&"room_401", Vector2(700, 520))
	await frames(5)
	var route: Array = monsters.navigation.path("corridor_4", "room_401")
	var corridor: Node = load(world.room_scenes[&"corridor_4"]).instantiate()
	check(route.size() == 1 and route[0].x == corridor.get_node("Passages/To401").position.x, "导航沿实际房间门连接")
	corridor.free()
	state.set_passage_state(&"door_room_401", 1)
	check(monsters.navigation.path("corridor_4", "room_401").is_empty(), "关锁的门不透传导航")
	state.set_passage_state(&"door_room_401", 0)
	set_monster("corridor_3", 200, "patrol")
	steps.clear()
	Input.action_press("move_right")
	await frames(40)
	Input.action_release("move_right")
	check(not steps.is_empty() and not steps.back().run, "真实行走产生脚步事件")
	steps.clear()
	Input.action_press("move_left")
	Input.action_press("run")
	await frames(25)
	Input.action_release("move_left")
	Input.action_release("run")
	check(not steps.is_empty() and steps.back().run, "真实奔跑产生更强脚步事件")
	steps.clear()
	var crouch_start: float = player.position.x
	var crouch_key := InputEventKey.new()
	crouch_key.physical_keycode = KEY_CTRL
	crouch_key.keycode = KEY_CTRL
	crouch_key.pressed = true
	Input.parse_input_event(crouch_key)
	Input.action_press("move_right")
	Input.action_press("run")
	await frames(40)
	check(player.crouching and is_equal_approx(player.velocity.x, player.crouch_speed) and steps.is_empty(), "Ctrl蹲行无脚步声，Shift不覆盖蹲速")
	check(player.position.x > crouch_start and player.visual.scale.y < 1, "蹲行有实际位移与蹲伏表现")
	Input.action_release("move_right")
	Input.action_release("run")
	crouch_key = InputEventKey.new()
	crouch_key.physical_keycode = KEY_CTRL
	crouch_key.keycode = KEY_CTRL
	crouch_key.pressed = false
	Input.parse_input_event(crouch_key)
	await frames(4)
	check(not player.crouching and is_equal_approx(player.visual.scale.y, 1), "松Ctrl恢复正常姿态")
	set_monster("room_401", player.position.x - 200, "patrol", 1)
	monsters.hear_noise(&"room_401", player.position, 1.5, &"run")
	check(monsters.record.mode == "investigate" and monsters.record.goal_x == player.position.x, "脚步声可令怪物调查玩家位置")
	set_monster("room_401", player.position.x + 500, "patrol", 1)
	var torch := give(&"flashlight", 1)
	items.instances[torch].enabled = true
	items.changed.emit()
	player.facing_direction = 1
	await frames(3)
	check(not monsters.sees_player() and monsters.notices_light(), "视距外但光照前方的怪物会注意亮光")
	monsters._physics_process(0.016)
	check(monsters.record.mode == "investigate", "光吸引进入调查状态")
	player.facing_direction = -1
	await frames(3)
	check(not monsters.notices_light(), "新手电只向面朝方向吸引，不照亮身后")
	items.drop_item(torch)
	set_monster("room_401", player.position.x - 180, "chase", 1)
	player.facing_direction = 1
	check(monsters.should_outline(), "同房间背后追逐显示轮廓")
	await picture("outline")
	monsters.record.mode = "patrol"
	check(not monsters.should_outline(), "普通巡逻不透过黑暗显示轮廓")
	monsters.record.mode = "chase"
	monsters.record.room = "corridor_4"
	check(not monsters.should_outline(), "不同房间不透墙显示轮廓")
	# 所有模态暂停时，怪物和冷却都冻结。
	set_monster("room_401", 300, "cooldown")
	monsters.record.timer = 15.0
	monsters.set_physics_process(true)
	bag.open_inventory()
	var frozen: Dictionary = monsters.record.duplicate(true)
	await frames(70)
	check(monsters.record == frozen, "背包暂停冻结怪物状态和重现冷却")
	bag.close_inventory()
	await frames(10)
	check(monsters.record.timer < 15 and monsters.record.timer > 14, "背包关闭后冷却继续")
	monsters.set_physics_process(false)
	# 抓取有前摇与演出；每次一档伤势，之后退场。
	clear_inventory()
	player.restore_injury(2)
	await near(Vector2(700, 520))
	set_monster("room_401", 680, "chase", 1)
	monsters._door_grace = 0
	monsters.set_physics_process(true)
	await frames(12)
	check(monsters.record.mode == "windup" and player.injury_level == 0, "近身先有抓取预警，不瞬间扣伤")
	await frames(45)
	check(monsters.record.mode == "grab" and not player.control_enabled and interaction.modal_open, "抓取进入功能演出并锁定玩家")
	await picture("grab")
	check(loop.save_now(), "抓取演出中可保存剩余阶段")
	check(loop.load_game(), "读取抓取演出")
	check(monsters.record.mode == "grab" and not player.control_enabled, "读档继续演出且保持输入锁")
	await frames(110)
	check(player.injury_level == 1 and monsters.record.mode == "cooldown" and player.control_enabled and not interaction.modal_open, "演出结束只扣一级，怪物退场且恢复操作")
	await frames(35)
	check(player.injury_level == 1, "同次抓取不会重复扣伤")
	monsters.set_physics_process(false)
	set_monster("room_401", 680, "chase", 1)
	monsters._door_grace = 0
	monsters.set_physics_process(true)
	await frames(150)
	check(player.injury_level == 2 and monsters.record.mode == "cooldown", "第二次抓取轻伤到重伤")
	monsters.set_physics_process(false)
	set_monster("room_401", 680, "chase", 1)
	monsters._door_grace = 0
	monsters.set_physics_process(true)
	var prior_loop: int = state.loop_number
	await frames(180)
	check(state.loop_number == prior_loop + 1 and player.injury_level == 0 and world.current_room.room_id == &"room_403", "第三次抓取进入已有死亡循环，完好重生")
	check(monsters.record.room == "corridor_4" and not player.is_hiding and player.control_enabled, "重生恢复门外怪物及玩家锁定状态")
	monsters.set_physics_process(false)
	# 五房衣柜、无目击躲藏、5秒巡查离开、当面入柜即死。
	for room in monsters.HIDE_ROOMS:
		world.restore_location(room, Vector2(1820, 520))
		await frames(4)
		check(monsters._hidden_point != null, "客房衣柜已接入：" + str(room))
	world.restore_location(&"room_401", Vector2(1820, 520))
	await frames(4)
	await near(monsters._hidden_point.position)
	set_monster("room_401", player.position.x - 320, "patrol", -1)
	interaction._select(monsters._hidden_point)
	await tap(KEY_E)
	check(player.is_hiding and not monsters._seen_hiding, "怪物背对时真实E成功藏入衣柜")
	check(loop.save_now() and loop.load_game(), "安全躲藏状态支持存读档")
	await frames(4)
	check(player.is_hiding and not player.visual.visible, "读档保持柜内而非暴露玩家")
	await picture("hide")
	monsters.set_physics_process(true)
	await frames(315)
	check(monsters.record.mode == "leaving" and player.is_hiding and player.injury_level == 0, "5秒巡查后自行离开，安全躲藏不伤玩家")
	for i in range(1000):
		if monsters.record.room == "corridor_4": break
		await frames(1)
	check(monsters.record.room == "corridor_4", "怪物沿门实际返回走廊")
	monsters.set_physics_process(false)
	await tap(KEY_ESCAPE)
	check(not player.is_hiding and player.visual.visible and player.control_enabled, "Esc离柜恢复人物与操作")
	set_monster("room_401", player.position.x - 90, "chase", 1)
	prior_loop = state.loop_number
	interaction._select(monsters._hidden_point)
	await tap(KEY_E)
	check(monsters._seen_hiding, "当面入柜被目击")
	monsters.set_physics_process(true)
	await frames(160)
	check(state.loop_number == prior_loop + 1 and player.injury_level == 0, "当面入柜判死亡，非普通一级伤害")
	monsters.set_physics_process(false)
	# 真实道具使用分别命中，退场路径相同。
	world.restore_location(&"room_401", Vector2(700, 520))
	await frames(4)
	for kind in [&"knife", &"crowbar", &"extinguisher", &"hairspray", &"bottle"]:
		clear_inventory()
		player.restore_injury(2)
		player.facing_direction = 1
		var item := give(kind, 1)
		if kind == &"hairspray": give(&"lighter", 2)
		inventory.select_for_use(item)
		set_monster("room_401", 745, "chase", -1)
		var repel_count := repels.size()
		interaction._using_hand_target = true
		if kind == &"bottle":
			press_e(true)
			for frame in range(20):
				await frames(1)
				monsters._poll_projectiles()
			press_e(false)
		else:
			await hold_e(60 if kind == &"crowbar" else 45)
		check(monsters.record.mode == "repelled" and repels.size() == repel_count + 1, "实际道具驱离一次：" + str(kind))
		monsters._physics_process(monsters.definition.repel_seconds + 0.01)
		check(monsters.record.mode == "cooldown" and is_equal_approx(float(monsters.record.timer), 15), "驱离同样进入15秒退场：" + str(kind))
		monsters._physics_process(14)
		check(monsters.record.mode == "cooldown", "冷却未满不重现：" + str(kind))
		monsters._physics_process(1.01)
		check(monsters.record.mode == "emerging" and monsters.record.room != str(world.current_room.room_id), "冷却结束从其他房间重新走出：" + str(kind))
	# 真冷却存档给重启验证。
	set_monster("corridor_3", 400, "cooldown")
	monsters.record.timer = 10.0
	check(loop.save_now(), "怪物房间与剩余冷却可保存")
	var bad: Dictionary = loop.snapshot().duplicate(true)
	bad.world_flags.monster.room = "invalid_room"
	check(not loop.saves.validate(bad), "非法怪物房间的损坏存档拒绝")
	bad = loop.snapshot().duplicate(true)
	bad.world_flags.monster.timer = -1
	check(not loop.saves.validate(bad), "负怪物计时拒绝")
	bad = loop.snapshot().duplicate(true)
	bad.world_flags.monster.mode = "unknown"
	check(not loop.saves.validate(bad), "未知怪物状态拒绝")
	print("MONSTER_SMOKE: %s (%d checks)" % ["PASS" if failures == 0 else "FAIL", checks])
	quit(0 if failures == 0 else 1)

func set_monster(room: String, x: float, mode: String, facing: int = 1) -> void:
	state.world_flags.monster = {"room": room, "x": x, "facing": facing, "mode": mode, "goal_room": room, "goal_x": x + 100, "timer": 0.0, "grace": 0.0, "lost": 0.0, "search_left": 5.0, "patrol_leg": 0, "fatal": false, "portal_left": 0.0}
	monsters._restore_actor()

func use_point(action: StringName) -> void:
	var point: Node = mainline.find_point(action)
	check(point != null, "主线机关存在：" + str(action))
	if point == null: return
	await near(point.global_position)
	interaction._select(point)
	await tap(KEY_E)

func picture(label: String) -> void:
	if "--capture-monster" not in OS.get_cmdline_user_args(): return
	await frames(3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/monster-%s.png" % label)
