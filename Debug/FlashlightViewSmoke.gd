extends "res://Debug/ItemsCompleteSmoke.gd"
var light: Node
var loop: Node

func _run() -> void:
	root.size = Vector2i(1280, 720)
	main = load("res://Scenes/Main.tscn").instantiate()
	main.monster_enabled = false
	main.persistence_enabled = false
	root.add_child(main)
	items = main.get_node("ItemWorldController")
	inventory = main.get_node("Inventory")
	world = main.get_node("WorldController")
	interaction = main.get_node("InteractionController")
	bag = main.get_node("InventoryWindow")
	player = main.get_node("Player")
	use_controller = main.get_node("ItemUseController")
	loop = main.get_node("LoopController")
	loop.saves.path = "user://flashlight_view_smoke.json"
	light = main.get_node("FlashlightController")
	await frames(8)
	await collect(&"flashlight_403")
	items.move_item(inventory.find_slot(&"flashlight_403"), 1)
	await tap(KEY_F)
	await near(Vector2(950, 520))
	check(light.mode == &"hand" and light.direction == Vector2.RIGHT, "手持朝右固定水平")
	var previous: Vector2 = light.origin
	motion(Vector2(10, 10))
	await frames(4)
	check(light.direction == Vector2.RIGHT and light.origin.is_equal_approx(previous), "鼠标左上不改变照向及手部位置")
	motion(Vector2(1200, 680))
	await frames(4)
	check(light.direction == Vector2.RIGHT and player.get_aim_direction(Vector2.ZERO) == Vector2.RIGHT, "鼠标右下同样不改变姿态")
	await capture_view("right")
	await check_visibility_pixels("朝右")
	Input.action_press("move_left")
	await frames(4)
	Input.action_release("move_left")
	await frames(3)
	check(light.direction == Vector2.LEFT and light.origin.x < player.global_position.x, "向左转身切换光照与手部")
	check(light.lamp.global_position.y < light.origin.y, "左右翻转保留光区上下偏移")
	await capture_view("left")
	await check_visibility_pixels("朝左")
	items.move_item(1, 0)
	await frames(4)
	check(light.mode == &"pocket" and light.direction == Vector2.LEFT and not player._aiming_light, "收入口袋保留开关且朝前，取消持灯姿态")
	check(is_equal_approx(float(light.visibility_material.get_shader_parameter("front_range")), light.front_range * light.pocket_scale), "口袋可见范围缩小")
	await capture_view("pocket")
	await tap(KEY_L)
	check(light.mode == &"off" and not light.lamp.visible and light.visibility_material.get_shader_parameter("light_on") == false, "L关闭照明和可见区域")
	await capture_view("off")
	await tap(KEY_F)
	bag.open_inventory()
	await frames(3)
	check(bag.opened and paused and light.visibility_canvas.layer < bag.layer, "遮罩位于背包和全部模态UI下方")
	await capture_view("inventory")
	bag.close_inventory()
	check(loop.save_now(), "固定朝向灯光正常保存")
	world.restore_location(&"room_405")
	await frames(4)
	check(loop.load_game(), "读取手电与角色朝向")
	await frames(4)
	check(light.direction == Vector2.LEFT and light.mode == &"pocket", "读档照向随保存的角色朝向，不依赖鼠标")
	await near(main.get_node("MainlineController").find_point(&"peek").global_position)
	interaction._select(main.get_node("MainlineController").find_point(&"peek"))
	await tap(KEY_E)
	check(main.get_node("PuzzleWindow").mode == "peek" and not paused, "猫眼保持原有独立视野与不暂停规则")
	await tap(KEY_ESCAPE)
	loop.request_death(&"light_test")
	for i in range(120):
		await frames(1)
		if not loop.busy: break
	await frames(3)
	check(light.mode == &"off" and player.facing_direction == 1 and not player._aiming_light, "死亡手电回位关闭，持灯姿态与方向复位")
	print("FLASHLIGHT_VIEW_SMOKE: %s (%d checks)" % ["PASS" if failures == 0 else "FAIL", checks])
	quit(0 if failures == 0 else 1)

func capture_view(label: String) -> void:
	if "--capture-light" not in OS.get_cmdline_user_args(): return
	await frames(3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/flashlight-view-%s.png" % label)

func check_visibility_pixels(label: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var transform: Transform2D = root.get_canvas_transform()
	var ahead: Vector2 = transform * (light.origin + Vector2(light.direction.x * 240, -110))
	var behind: Vector2 = transform * (light.origin + Vector2(-light.direction.x * 270, -110))
	var front_pixel := image.get_pixelv(Vector2i(ahead))
	var back_pixel := image.get_pixelv(Vector2i(behind))
	check(front_pixel.get_luminance() > back_pixel.get_luminance() * 4 + 0.02, label + "实际渲染前方明亮、背后接近黑色")
