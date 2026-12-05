extends "res://Debug/ItemsCompleteSmoke.gd"
var monsters: Node
var loop: Node
var state: Node
var mainline: Node
var view: CanvasLayer

func _run() -> void:
	root.size = Vector2i(1280, 720)
	main = load("res://Scenes/Main.tscn").instantiate()
	main.persistence_enabled = false
	root.add_child(main)
	items = main.get_node("ItemWorldController")
	inventory = main.get_node("Inventory")
	world = main.get_node("WorldController")
	interaction = main.get_node("InteractionController")
	bag = main.get_node("InventoryWindow")
	player = main.get_node("Player")
	use_controller = main.get_node("ItemUseController")
	monsters = main.get_node("MonsterController")
	loop = main.get_node("LoopController")
	state = loop.state
	loop.saves.path = "user://monster_traversal_smoke.json"
	mainline = main.get_node("MainlineController")
	view = main.get_node("PuzzleWindow")
	await frames(8)
	world.restore_location(&"corridor_4", Vector2(900, 520))
	await frames(5)
	# 持续追逐跨两个真实门口，非当前区域照常移动，不依靠瞬移。
	set_monster("corridor_4", 650, "chase", 1)
	await travel("To405")
	check(monsters.record.mode == "chase" and monsters.record.goal_room == "room_405", "玩家换房后追逐目标跟随到正确房间")
	player.place_in_room(Vector2(700, 520), world.current_room.get_camera_bounds())
	for i in range(900):
		await frames(1)
		if monsters.record.room == "room_405": break
	check(monsters.record.room == "room_405" and monsters.actor.visible, "追逐怪物沿405入口进入，当前房间显示实例")
	check(absf(float(monsters.record.x) - world.current_room.get_node("SpawnPoints/FromCorridor").position.x) < 80, "怪物从门口位置入场，没有直接贴到玩家")
	# 暂停不仅冻结怪物脚本，也冻结巡查、冷却和抓取计时。
	for mode in ["patrol", "search", "cooldown"]:
		monsters.set_physics_process(false)
		set_monster("corridor_3", 600, mode, 1)
		monsters.record.timer = 10.0
		monsters.record.search_left = 4.0
		monsters.set_physics_process(true)
		check(loop.window.open_menu(), "可打开暂停菜单：" + mode)
		var frozen: Dictionary = monsters.record.duplicate(true)
		await frames(35)
		check(monsters.record == frozen, "菜单冻结怪物全部状态：" + mode)
		loop.window.close_window()
	monsters.set_physics_process(false)
	set_monster("corridor_3", 600, "patrol", 1)
	var point: Node = mainline.find_point(&"hole")
	await near(point.global_position)
	interaction._select(point)
	await tap(KEY_E)
	monsters.set_physics_process(true)
	var frozen: Dictionary = monsters.record.duplicate(true)
	await frames(40)
	check(view.mode == "hole" and paused and monsters.record == frozen, "传物界面同样暂停怪物")
	await tap(KEY_ESCAPE)
	monsters.set_physics_process(false)
	# 背后轮廓也要有物理视线，不能隔家具遮挡显示。
	world.restore_location(&"room_401", Vector2(1000, 520))
	await frames(5)
	set_monster("room_401", 820, "chase", 1)
	player.facing_direction = 1
	check(monsters.should_outline(), "无遮挡背后追逐轮廓可见")
	var obstacle := StaticBody2D.new()
	obstacle.collision_layer = 1
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(30, 200)
	collision.shape = shape
	obstacle.add_child(collision)
	world.current_room.add_child(obstacle)
	obstacle.position = Vector2(910, 450)
	await frames(4)
	check(not monsters.should_outline() and not monsters.sees_player(), "实体遮挡阻止轮廓及视线感知")
	obstacle.queue_free()
	await frames(4)
	# 刷新源门口在屏幕内时不允许从该房间出现。
	world.restore_location(&"corridor_4", Vector2(1100, 520))
	await frames(4)
	monsters.definition = monsters.definition.duplicate()
	monsters.definition.spawn_rooms.assign([&"room_405"])
	set_monster("corridor_4", 300, "cooldown", 1)
	monsters.record.timer = 0.0
	monsters._choose_respawn()
	check(monsters.record.mode == "cooldown", "唯一候选405门在玩家视野内时延后出现")
	world.restore_location(&"room_405", Vector2(900, 520))
	await frames(4)
	monsters._choose_respawn()
	check(monsters.record.mode == "cooldown", "候选是玩家当前房间时同样延后出现")
	world.restore_location(&"room_301", Vector2(900, 520))
	await frames(4)
	monsters._choose_respawn()
	check(monsters.record.mode == "emerging" and monsters.record.room == "room_405" and is_equal_approx(float(monsters.record.grace), 3), "安全候选出现，并有3秒攻击缓冲")
	monsters.definition = load("res://Data/Monster/Default.tres")
	# 看猫眼不会暂停或让入室怪物失去攻击能力。
	world.restore_location(&"room_403", Vector2(1490, 520))
	await frames(4)
	await near(mainline.find_point(&"peek").position)
	set_monster("room_403", player.position.x + 20, "chase", -1)
	monsters._door_grace = 0
	interaction._select(mainline.find_point(&"peek"))
	await tap(KEY_E)
	check(view.mode == "peek" and not paused, "开启猫眼时世界仍运行")
	monsters.set_physics_process(true)
	await frames(70)
	check(monsters.record.mode == "grab" and view.mode.is_empty() and not player.control_enabled, "房内怪物可中断猫眼抓取，猫眼不是无敌暂停")
	await frames(100)
	check(player.injury_level == 1 and not interaction.modal_open and player.control_enabled, "猫眼抓取结束恢复正确，伤势只扣一档")
	monsters.set_physics_process(false)
	# 当面入柜时读档不能清除已被看见的致命结果。
	world.restore_location(&"room_401", Vector2(1820, 520))
	await frames(4)
	await near(monsters._hidden_point.position)
	set_monster("room_401", player.position.x - 50, "chase", 1)
	interaction._select(monsters._hidden_point)
	await tap(KEY_E)
	check(monsters.record.mode == "grab" and monsters.record.fatal, "当面入柜立即记录致命抓取状态")
	check(loop.save_now() and loop.load_game(), "保存读取目击后的演出")
	check(monsters.record.mode == "grab" and monsters.record.fatal and not player.control_enabled, "读档不会把被看见的衣柜变成安全躲藏")
	monsters.set_physics_process(true)
	var prior: int = state.loop_number
	await frames(180)
	check(state.loop_number == prior + 1 and not paused and player.control_enabled, "致命演出读取后仍完成死亡与重生")
	print("MONSTER_TRAVERSAL_SMOKE: %s (%d checks)" % ["PASS" if failures == 0 else "FAIL", checks])
	quit(0 if failures == 0 else 1)

func set_monster(room: String, x: float, mode: String, facing: int) -> void:
	state.world_flags.monster = {"room": room, "x": x, "facing": facing, "mode": mode, "goal_room": room, "goal_x": x + 100, "timer": 0.0, "grace": 0.0, "lost": 0.0, "search_left": 5.0, "patrol_leg": 0, "fatal": false, "portal_left": 0.0}
	monsters._restore_actor()
