extends "res://Debug/ItemsCompleteSmoke.gd"
var crafting: Node
var view: CanvasLayer
var loop: Node

func _run() -> void:
	root.size = Vector2i(1280, 720)
	main = load("res://Scenes/Main.tscn").instantiate()
	main.monster_enabled = false
	main.persistence_enabled = false
	main.mechanisms_enabled = false
	root.add_child(main)
	items = main.get_node("ItemWorldController")
	inventory = main.get_node("Inventory")
	world = main.get_node("WorldController")
	interaction = main.get_node("InteractionController")
	bag = main.get_node("InventoryWindow")
	player = main.get_node("Player")
	use_controller = main.get_node("ItemUseController")
	crafting = main.get_node("CraftingController")
	view = main.get_node("CraftingWindow")
	loop = main.get_node("LoopController")
	loop.saves.path = "user://crafting_smoke.json"
	await frames(8)
	if "--restart-read" in OS.get_cmdline_user_args():
		loop.saves.path = "user://crafting_restart.json"
		check(loop.load_game(), "独立进程读取复合成品存档")
		var found := false
		for id in items.instances:
			if items.instances[id].type_id == &"spear_wood":
				var child: StringName = items.instances[id].materials[1]
				found = items.instances[child].owner == &"component" and count_world(id) == 1
		check(found, "独立进程恢复嵌套归属且地面仅一件成品")
		print("CRAFTING_RESTART: %s" % ("PASS" if failures == 0 else "FAIL"))
		quit(0 if failures == 0 else 1)
		return
	await near(Vector2(30, 520))
	check(crafting.errors.is_empty() and crafting.recipes.size() == 5, "五条有效配方来自资源目录")
	await tap(KEY_C)
	check(view.opened and paused and not player.control_enabled, "真实C打开合成，暂停世界并锁输入")
	var elapsed: float = loop.state.total_seconds
	await frames(12)
	await tap(KEY_E)
	await tap(KEY_J)
	check(loop.state.total_seconds == elapsed and not interaction.reading and not bag.opened, "合成冻结时钟，不穿透E/J")
	var before: Dictionary = items.instances.duplicate(true)
	check(not crafting.craft(&"bound_knife").is_empty() and items.instances == before, "缺料不修改实例")
	await visual_capture("missing")
	await tap(KEY_C)
	check(not view.opened and not paused and player.control_enabled, "C关闭恢复输入")
	var knife := give(&"knife", 1)
	var cloth := give(&"cloth", 2)
	await tap(KEY_C)
	await click(view.list.get_child(0))
	check(not view.make_button.disabled, "两手材料满足配方按钮启用")
	await visual_capture("ready")
	await click(view.make_button)
	var bound: StringName = crafting.last_product
	check(items.instances[bound].type_id == &"bound_knife" and inventory.is_held(bound), "真实按钮制作绑刀，接替材料手格")
	check(items.instances[knife].owner == &"component" and items.instances[cloth].container_id == bound, "绑定原料，不复制小刀")
	check(not crafting.craft(&"bound_knife").is_empty(), "重复点击不重复提交")
	await tap(KEY_ESCAPE)
	var beam := ground(&"beam")
	await tap(KEY_C)
	check(crafting.craft(&"spear_wood").is_empty(), "地面木梁和手持绑刀制作长矛")
	var spear: StringName = crafting.last_product
	check(items.instances[spear].owner == &"world" and items.instances[bound].container_id == spear, "大件产物地面，保留嵌套材料")
	view.select_recipe(&"spear_wood")
	await frames(3)
	if "--capture-crafting" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/crafting-window.png")
	await tap(KEY_ESCAPE)
	check(loop.save_now() and not loop.saves.load_game().is_empty(), "嵌套材料可保存且通过JSON校验")
	loop.saves.path = "user://crafting_restart.json"
	check(loop.save_now(), "保存供独立进程验证的正式配方成品")
	loop.saves.path = "user://crafting_smoke.json"
	world.restore_location(&"room_405")
	await frames(4)
	check(loop.load_game() and world.current_room.room_id == &"room_403", "读档恢复房间与复合物品")
	await frames(4)
	check(count_world(spear) == 1 and count_world(beam) == 0 and count_world(knife) == 0, "读档不同时出现成品和材料")
	await near(pickup(spear).global_position)
	check(items.pick_up(pickup(spear), interaction), "双手长矛拾取")
	loop.request_death(&"crafting_test")
	await wait_death()
	check(items.instances[spear].owner == &"corpse", "合成品随真实死亡进入尸体")
	loop.request_death(&"crafting_test")
	await wait_death()
	check(items.instances[spear].owner == &"world" and items.instances[knife].owner == &"component", "旧尸体清理回位成品，不复制内含小刀")
	check(loop.save_now(), "连续死亡后可保存")
	clear_inventory()
	await near(Vector2(30, 520))
	var pole := ground(&"mop_pole")
	give(&"bound_knife", 1)
	await tap(KEY_C)
	check(crafting.craft(&"spear_mop").is_empty(), "拖把杆长矛配方可制作")
	check(items.instances[pole].container_id == crafting.last_product, "拖把杆归属成品")
	view.close_window()
	clear_inventory()
	var rope_materials := [give(&"cloth", 1), give(&"cloth", 2)]
	await tap(KEY_C)
	view.select_recipe(&"rope")
	before = items.instances.duplicate(true)
	check(not crafting.craft(&"rope").is_empty() and items.instances == before, "只有两条布时不制作且不消耗")
	rope_materials.append(give(&"cloth", 0))
	view.refresh_details()
	check(not view.make_button.disabled, "两手各一布条加口袋一布条，按钮立即可制作")
	await visual_capture("rope-hands")
	check(crafting.craft(&"rope").is_empty(), "双手不腾空，三条随身布直接制作绳索")
	var rope: StringName = crafting.last_product
	check(items.instances[rope].materials.size() == 3 and items.instances[rope].owner == &"world", "绳索包含三件材料，产物地面")
	for id in rope_materials:
		check(items.instances[id].owner == &"component", "布条完整提交为组件")
	view.close_window()
	clear_inventory()
	give(&"cloth", 0)
	give(&"bandage", 3)
	give(&"painkillers", 1)
	give(&"lighter", 2)
	await tap(KEY_C)
	view.select_recipe(&"care_kit")
	check(crafting.craft(&"care_kit").is_empty(), "两手拿无关物品也可用口袋材料合成护理包")
	var kit: StringName = crafting.last_product
	check(items.definition_for(kit).heal_levels == 2 and items.definition_for(kit).use_seconds == 6, "护理包恢复两级，单手6秒")
	view.close_window()
	items.drop_item(inventory.slots[1])
	items.drop_item(inventory.slots[2])
	inventory.move_item(inventory.find_slot(kit), 1)
	player.apply_injury(2)
	check(inventory.slots[2].is_empty() and not items.move_item(inventory.find_slot(kit), 2), "重伤禁用右手")
	inventory.select_for_use(kit)
	await hold_e(90)
	check(player.injury_level == 2 and items.instances[kit].owner == &"inventory", "护理中断不消耗")
	await hold_e(370)
	check(player.injury_level == 0 and items.instances[kit].owner == &"consumed", "重伤单手护理6秒恢复完好")
	check(not items.instances[kit].has("materials") and loop.save_now(), "护理消耗同步退役组件，存档通过")
	clear_inventory()
	var bandage := give(&"bandage", 1)
	var right := give(&"cloth", 2)
	player.apply_injury(2)
	check(items.instances[right].owner == &"world", "重伤右手物品落地")
	inventory.select_for_use(bandage)
	check(not use_controller.begin_selected(), "重伤不能双手包扎")
	check(not inventory.placement_error(ground(&"crowbar")).is_empty(), "重伤拒绝双手大件")
	give(&"cloth", 0)
	give(&"cloth", 3)
	check(not inventory.placement_error(ground(&"painkillers")).is_empty(), "禁用右手不计作背包空位")
	player.restore_injury(2)
	clear_inventory()
	var held_pole := give(&"mop_pole")
	var pocket_blade := give(&"bound_knife", 0)
	await tap(KEY_C)
	check(crafting.craft(&"spear_mop").is_empty() and items.instances[held_pole].owner == &"component" and items.instances[pocket_blade].owner == &"component", "双手持杆与口袋绑刀直接制作，无需先落地")
	view.close_window()
	clear_inventory()
	player.apply_injury(2)
	give(&"cloth", 0)
	give(&"bandage", 3)
	await tap(KEY_C)
	check(crafting.craft(&"care_kit").is_empty(), "重伤仍可用随身材料制作护理包")
	view.close_window()
	items.consume(crafting.last_product)
	player.restore_injury(2)
	clear_inventory()
	player.apply_injury()
	Input.action_press("move_right")
	Input.action_press("run")
	await frames(4)
	check(is_equal_approx(player.velocity.x, player.run_speed * 0.8), "轻伤真实奔跑速度降低20%")
	player.apply_injury()
	await frames(4)
	check(is_equal_approx(player.velocity.x, player.walk_speed), "重伤按Shift仍只能行走")
	Input.action_release("move_right")
	Input.action_release("run")
	player.restore_injury(2)
	world.restore_location(&"room_405")
	await frames(4)
	await near(Vector2(100, 520))
	var custom := HotelItemDefinition.new()
	custom.type_id = &"custom_material"
	custom.display_name = "扩展测试物品"
	var library := HotelItemLibrary.new()
	library.items.assign([custom])
	check(HotelItemCatalog.new(library).get_definition(custom.type_id) == custom, "新物品资源目录登记")
	library.items.append(custom)
	check(not HotelItemCatalog.new(library).errors.is_empty(), "重复物品ID报告错误")
	items.catalog.definitions[custom.type_id] = custom
	var ingredient := HotelRecipeIngredient.new()
	ingredient.item = items.catalog.get_definition(&"cloth")
	ingredient.quantity = 2
	var recipe := HotelRecipeDefinition.new()
	recipe.recipe_id = &"custom_recipe"
	recipe.product = custom
	recipe.ingredients.assign([ingredient])
	var book := HotelRecipeBook.new()
	book.recipes.assign([recipe])
	crafting.recipe_book = book
	crafting.reload_recipes()
	check(crafting.errors.is_empty() and crafting.recipes.has(&"custom_recipe"), "新增配方仅资源配置即可识别")
	ingredient.quantity = 0
	check(not crafting.configuration_error(recipe).is_empty(), "零材料数量拒绝配置")
	ingredient.quantity = 2
	recipe.ingredients.append(ingredient)
	check(not crafting.plan(recipe).error.is_empty(), "重复材料行按总数检查，不复用实例")
	recipe.ingredients.pop_back()
	var far := ground(&"cloth", Vector2(800, 520))
	give(&"cloth", 0)
	await tap(KEY_C)
	before = items.instances.duplicate(true)
	check(not crafting.craft(&"custom_recipe").is_empty() and items.instances == before, "远处材料不计入，失败零消耗")
	items.instances[far].position = player.position
	check(crafting.craft(&"custom_recipe").is_empty(), "自定义配方生成自定义产物")
	var custom_product: StringName = crafting.last_product
	view.close_window()
	check(loop.save_now(), "自定义物品材料关系可存档")
	clear_inventory()
	for index in range(4):
		give(&"painkillers", index)
	ground(&"cloth")
	ground(&"cloth")
	await tap(KEY_C)
	before = items.instances.duplicate(true)
	check(not crafting.craft(&"custom_recipe").is_empty() and items.instances == before, "产物容量不足不吞脚边材料")
	var old_slots: Array = inventory.slots.duplicate()
	var ground_cloth := ground(&"cloth")
	check(items.create_crafted_item(custom.type_id, [ground_cloth], false).is_empty() and inventory.slots == old_slots and items.instances[ground_cloth].owner == &"world", "提交失败回滚归属和槽位")
	book.recipes.append(recipe)
	crafting.reload_recipes()
	check(not crafting.errors.is_empty(), "重复配方ID报告错误")
	view.close_window()
	crafting.recipe_book = load("res://Data/RecipeBook.tres")
	clear_inventory()
	items.instances[custom_product].owner = &"corpse"
	items.instances[custom_product].corpse_id = &"test_old"
	items.clear_old_corpse(&"test_old")
	check(items.instances[custom_product].owner == &"destroyed" and not items.instances[custom_product].has("materials"), "普通复合品清理连同组件退役")
	await tap(KEY_C)
	await tap(KEY_TAB)
	check(bag.opened and not view.opened and paused, "Tab切背包，无暂停锁泄漏")
	bag.close_inventory()
	await tap(KEY_C)
	loop.request_death(&"crafting_ui")
	await wait_death()
	check(not view.opened and not paused and player.control_enabled, "合成界面死亡正确关闭恢复")
	check(loop.save_now(), "全部流程后快照校验通过")
	print("CRAFTING_SMOKE: %s (%d checks)" % ["PASS" if failures == 0 else "FAIL", checks])
	quit(0 if failures == 0 else 1)

func ground(type_id: StringName, point: Vector2 = Vector2(-1, -1)) -> StringName:
	serial += 1
	var id := StringName("ground_test_" + str(serial))
	items.register_instance(id, type_id, world.current_room.room_id, player.position if point.x < 0 else point)
	items.refresh_instance(id)
	return id

func visual_capture(label: String) -> void:
	if "--capture-crafting" not in OS.get_cmdline_user_args():
		return
	await frames(3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/crafting-%s.png" % label)

func wait_death() -> void:
	for i in range(180):
		await frames(1)
		if not loop.busy:
			return
	check(false, "死亡流程应结束")
