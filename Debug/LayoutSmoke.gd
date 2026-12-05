extends "res://Debug/ItemsCompleteSmoke.gd"
var loop: Node
var mainline: Node
var monsters: Node
var state: Node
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
	mainline = main.get_node("MainlineController")
	monsters = main.get_node("MonsterController")
	loop = main.get_node("LoopController")
	state = loop.state
	monsters.set_physics_process(false)
	loop.saves.path = "user://layout_smoke.json"
	await frames(8)
	if "--restart-read" in OS.get_cmdline_user_args():
		check(loop.load_game(), "独立进程读取走廊存档")
		check(world.current_room.room_id == &"corridor_3" and player.position.y == 520, "重启后恢复三楼走廊位置")
		print("LAYOUT_RESTART: %s" % ("PASS" if failures == 0 else "FAIL"))
		quit(0 if failures == 0 else 1)
		return
	for room_id in mainline.SEARCH_ROOMS:
		check(world.restore_location(room_id), "参考布局房间可加载：" + str(room_id))
		await frames(4)
		var room: HotelRoom = world.current_room
		check(room.get_node("Passages/ToCorridor").position.x == 140 and room.get_node("SpawnPoints/FromCorridor").position.x == 240, "房门靠左且落点在室内："+str(room_id))
		for key in [&"search0", &"search1"]:
			var marker: Marker2D = room.get_node("LayoutPoints/"+str(key))
			var found := false
			for child in room.get_node("Contents").get_children():
				if "candidate_index" in child and child.action_id == &"search" and child.position == marker.position: found = true
			check(found, "藏点按家具标记部署："+str(room_id)+"/"+str(key))
		if room_id in monsters.HIDE_ROOMS:
			check(monsters._hidden_point.position == room.layout_point(&"wardrobe", Vector2.ZERO), "可躲藏柜与参考位置一致："+str(room_id))
		await capture_room(str(room_id))
	world.restore_location(&"room_403")
	await frames(4)
	check(mainline.find_point(&"peek").position.x == 140 and mainline.find_point(&"hole").position.x == 1850, "403左门猫眼、右墙洞")
	check(pickup(&"flashlight_403").position.x < pickup(&"alarm_403").position.x and pickup(&"alarm_403").position.x < monsters._hidden_point.position.x, "403床头手电→CRT闹钟→衣柜顺序")
	await collect(&"alarm_403")
	loop.window.alarm_value.value = 8
	await tap(KEY_ENTER)
	await near(mainline.find_point(&"hole").global_position)
	interaction._select(mainline.find_point(&"hole"))
	await tap(KEY_E)
	check(mainline.transfer_item(&"alarm_403").is_empty() and items.instances[&"alarm_403"].position.x == 130, "墙洞向405左侧送出，同一物品保持倒计时")
	mainline.window.close_window()
	world.restore_location(&"corridor_4")
	await frames(4)
	var passages: Node = world.current_room.get_node("Passages")
	check(passages.get_node("To401").position.x < passages.get_node("To402").position.x and passages.get_node("To402").position.x < passages.get_node("To403").position.x and passages.get_node("To403").position.x < passages.get_node("To405").position.x, "4F门序401-402-403-405")
	check(world.current_room.get_node("Contents/Elevator").position.x > passages.get_node("To405").position.x, "禁用电梯在客房右侧、楼梯入口之前")
	await capture_room("corridor_4")
	await travel("Downstairs")
	check(world.current_room.room_id == &"corridor_3" and player.position.y == 520, "四楼走廊按E直接下到三楼")
	passages = world.current_room.get_node("Passages")
	check(passages.get_child_count() == 6, "三楼四个房门和上下楼两个入口")
	check(passages.get_node("Upstairs").position.distance_to(passages.get_node("Downstairs").position) > 160, "上下楼交互范围分开")
	check(passages.get_node("To301").position.x < passages.get_node("ToCleaning").position.x and passages.get_node("ToCleaning").position.x < passages.get_node("ToStaff").position.x and passages.get_node("ToStaff").position.x < passages.get_node("ToDining").position.x, "三楼房门顺序保留")
	await capture_room("corridor_3")
	check(loop.save_now() and loop.load_game(), "走廊上下楼后存读档")
	check(loop.save_now(), "写出独立重启走廊快照")
	await travel("Downstairs")
	check(world.current_room.room_id == &"corridor_2", "三楼走廊直接下到二楼")
	check(mainline.find_point(&"exit").position.x < mainline.find_point(&"exit_notice").position.x, "二楼出口布局保留")
	await capture_room("corridor_2")
	await travel("Upstairs")
	check(world.current_room.room_id == &"corridor_3", "二楼直接上到三楼")
	await travel("Upstairs")
	check(world.current_room.room_id == &"corridor_4", "三楼直接上到四楼")
	check(not world.room_scenes.has(&"stairwell"), "独立楼梯区域已移除")
	var route: Array = monsters.navigation.path("corridor_4", "corridor_2")
	check(route.size() == 2 and route[0].to == "corridor_3" and route[1].to == "corridor_2", "怪物沿走廊逐层通行")
	# 验证旧存档里玩家和掉落物迁出已删除区域。
	var legacy: Dictionary = loop.snapshot().duplicate(true)
	legacy.world_flags.layout_revision = 1
	legacy.player_record.room_id = &"stairwell"
	legacy.player_record.position = Vector2(1700, 900)
	var dropped := give(&"cloth", 0)
	items.drop_item(dropped)
	legacy.item_instances = items.instances.duplicate(true)
	legacy.item_instances[dropped].room_id = &"stairwell"
	legacy.item_instances[dropped].position = Vector2(1700, 1100)
	var legacy_file := FileAccess.open("user://layout_stairs_legacy_smoke.json", FileAccess.WRITE)
	legacy_file.store_string(JSON.stringify(loop.saves.encode(legacy)))
	legacy_file.close()
	legacy = loop.saves.read_file("user://layout_stairs_legacy_smoke.json")
	check(not legacy.is_empty(), "旧楼梯JSON存档经迁移和完整验证可读取")
	check(legacy.player_record.room_id == &"corridor_3" and legacy.player_record.position.y == 520, "旧楼梯玩家迁移回三楼走廊")
	check(legacy.item_instances[dropped].room_id == &"corridor_2" and legacy.item_instances[dropped].position == Vector2(1120, 520), "旧楼梯掉落物保留并迁移到二楼")
	# 旧来源点迁移保护已经丢弃在别处的物品。
	var data: Dictionary = loop.snapshot().duplicate(true)
	data.world_flags.erase("layout_revision")
	data.item_instances[&"flashlight_403"].position = Vector2(470,520)
	data.item_instances[&"flashlight_403"].origin_position = Vector2(470,520)
	data.item_instances[&"flashlight_403"].owner = &"world"
	data.item_instances[&"alarm_403"].origin_position = Vector2(630,520)
	preload("res://Scripts/World/LayoutMigration.gd").migrate(data,world)
	check(data.item_instances[&"flashlight_403"].position.x == 600 and data.item_instances[&"flashlight_403"].origin_position.x == 600, "旧初始手电迁移到新床头柜")
	check(data.item_instances[&"alarm_403"].room_id == &"room_405" and data.item_instances[&"alarm_403"].position.x == 130 and data.item_instances[&"alarm_403"].origin_position.x == 1320, "已传递物品保留现位置，只更新原始来源")
	data.world_flags.erase("layout_revision")
	data.player_record.room_id = &"corridor_3"
	data.player_record.position = Vector2(1000,560)
	data.world_flags.erase("monster")
	data.corpse = {}
	var file := FileAccess.open("user://layout_legacy_smoke.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(loop.saves.encode(data)))
	file.close()
	var migrated: Dictionary = loop.saves.read_file("user://layout_legacy_smoke.json")
	check(not migrated.is_empty() and migrated.player_record.position.y == 520, "旧3F地面560的真实JSON可迁移读取，不被新范围拒绝")
	print("LAYOUT_SMOKE: %s (%d checks)" % ["PASS" if failures == 0 else "FAIL", checks])
	quit(0 if failures == 0 else 1)

func walk(direction: int, seconds: float) -> void:
	Input.action_press("move_right" if direction > 0 else "move_left")
	Input.action_press("run")
	await frames(int(seconds*60))
	Input.action_release("move_left")
	Input.action_release("move_right")
	Input.action_release("run")
	await frames(3)

func capture_room(name: String) -> void:
	if "--capture-layout" not in OS.get_cmdline_user_args(): return
	player.set_physics_process(false)
	var prior_zoom: Vector2 = player.camera.zoom
	var prior_position: Vector2 = player.camera.global_position
	var light := main.get_node("FlashlightController")
	var darkness: float = light.unlit_darkness
	light.unlit_darkness = 0
	player.camera.zoom = Vector2.ONE * minf(1280.0/world.current_room.room_size.x, 680.0/world.current_room.room_size.y)
	player.camera.global_position = world.current_room.room_size / 2
	player.camera.force_update_scroll()
	await frames(3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/layout-%s.png" % name)
	player.camera.zoom = prior_zoom
	player.camera.global_position = prior_position
	player.camera.force_update_scroll()
	light.unlit_darkness = darkness
	player.set_physics_process(true)
