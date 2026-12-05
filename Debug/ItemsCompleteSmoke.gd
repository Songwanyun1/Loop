extends "res://Debug/ItemsSmoke.gd"

## 正式道具的失败/中断/耗尽/实例归属与跨房间接口验收。
var use_controller: Node
var serial: int = 0
var effect_count: int = 0
var last_effect: Dictionary = {}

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
	use_controller.effect_requested.connect(func(_kind, context): effect_count += 1; last_effect = context)
	await frames(8)
	check(items.catalog.definitions.size() == 32, "正式配置含护理包，另保留一个旧测试类型")
	check(items.has_record(&"pager") and items.has_record(&"card_402") and inventory.slots.count(&"") == 4, "BP与房卡首次携带且不占四格")
	items.transfer_records_to_corpse(&"corpse_A")
	check(not items.has_record(&"card_402") and not items.has_record(&"pager"), "B规则转尸体后立刻失去持有资格")
	check(items.recover_records_from_corpse(&"wrong") == 0, "不能从错误尸体取回记录")
	check(items.recover_records_from_corpse(&"corpse_A") == 2 and items.recover_records_from_corpse(&"corpse_A") == 0, "只能取回本尸体且重复取回不复制")
	for type_id in items.catalog.definitions:
		var definition: HotelItemDefinition = items.catalog.get_definition(type_id)
		check(not definition.display_name.is_empty() and not definition.description.is_empty(), "物品有名称与简介：" + str(type_id))
		if not definition.portable or definition.record_only or definition.evidence:
			continue
		clear_inventory()
		var id := give(type_id)
		check(inventory.is_held(id), "能手持：" + str(type_id))
		var before: Array = inventory.slots.duplicate()
		if definition.two_handed:
			check(inventory.slots[1] == id and inventory.slots[2] == id and not items.move_item(2, 0) and inventory.slots == before, "双手完整占用且不能放入口袋：" + str(type_id))
		else:
			check(items.move_item(1, 0) and not use_controller.begin_selected(), "口袋内不可主动使用：" + str(type_id))
		check(items.drop_item(id) and count_world(id) == 1, "丢弃只生成一件：" + str(type_id))
		items.restore_room(world.current_room)
		check(count_world(id) == 1, "重复应用房间记录不复制：" + str(type_id))
		var node := pickup(id)
		await near(node.global_position)
		check(items.pick_up(node, interaction), "真实范围可以重新拾取：" + str(type_id))
		await frames(2)
		check(count_world(id) == 0 and items.instances[id].owner == &"inventory", "回收后地面消失且归属唯一：" + str(type_id))
	clear_inventory()
	await near(Vector2(30, 520))
	var med := give(&"painkillers")
	check(not use_controller.begin_selected() and items.instances[med].owner == &"inventory", "无伤不吃药且不消耗")
	player.apply_injury(2)
	await hold_e(30)
	check(player.injury_level == 2 and items.instances[med].owner == &"inventory", "未读完松E不治疗、不消耗")
	press_e(true)
	await frames(15)
	Input.action_press("move_right")
	await frames(5)
	Input.action_release("move_right")
	press_e(false)
	await frames(3)
	check(use_controller.active_id.is_empty() and items.instances[med].owner == &"inventory", "移动中断用药且不消耗")
	await near(Vector2(30, 520))
	press_e(true)
	await frames(190)
	press_e(false)
	await frames(3)
	check(player.injury_level == 1 and items.instances[med].owner == &"consumed", "长按3秒治疗一级且只消耗一次")
	clear_inventory()
	var cancelled_med := give(&"painkillers")
	interaction._using_hand_target = true
	press_e(true)
	await frames(15)
	bag.open_inventory()
	await frames(200)
	bag.close_inventory()
	press_e(false)
	check(use_controller.active_id.is_empty() and items.instances[cancelled_med].owner == &"inventory", "打开背包取消读条，暂停和关闭后不会补交消耗")
	interaction._using_hand_target = true
	press_e(true)
	await frames(15)
	player.apply_injury()
	await frames(3)
	press_e(false)
	check(use_controller.active_id.is_empty() and items.instances[cancelled_med].owner == &"inventory", "受伤中断道具使用且不消耗")
	player.restore_injury()
	interaction._using_hand_target = true
	press_e(true)
	await frames(15)
	items.move_item(1, 0)
	await frames(3)
	press_e(false)
	check(use_controller.active_id.is_empty() and items.instances[cancelled_med].owner == &"inventory", "使用中移入口袋取消读条，不在口袋偷偷完成")
	clear_inventory()
	var bandage := give(&"bandage")
	var other := give(&"knife", 2)
	inventory.active_id = bandage
	check(not use_controller.begin_selected() and items.instances[bandage].owner == &"inventory", "包扎需要另一手空出，不自动移动物品")
	# 腾空测试用的另一只手，不把关键道具保底回位当成包扎动作的一部分。
	items.instances[other].owner = &"consumed"
	inventory.remove(other)
	await hold_e(370)
	check(player.injury_level == 0 and items.instances[bandage].owner == &"consumed", "绷带6秒完成治疗")
	player.apply_injury()
	var cloth := give(&"cloth")
	await hold_e(490)
	check(player.injury_level == 0 and items.instances[cloth].owner == &"consumed", "布条8秒应急包扎可实际执行")
	clear_inventory()
	var radio := give(&"radio")
	await tap(KEY_E)
	check(items.instances[radio].enabled and items.instances[radio].remaining > 19, "E启动收音机20秒")
	items.drop_item(radio)
	var remaining: float = items.instances[radio].remaining
	await travel("ToCorridor")
	await frames(70)
	check(items.instances[radio].remaining < remaining and items.instances[radio].enabled, "离开房间后收音机继续计时")
	bag.open_inventory()
	remaining = items.instances[radio].remaining
	await frames(30)
	check(is_equal_approx(remaining, items.instances[radio].remaining), "背包暂停冻结设备运行")
	bag.close_inventory()
	await frames(1250)
	check(not items.instances[radio].enabled, "收音机20秒结束自动停止")
	await travel("To403")
	await near(Vector2(30, 520))
	var knife := give(&"knife")
	var art: HotelItemDefinition = items.definition_for(knife)
	var texture := GradientTexture2D.new()
	art.hand_texture = texture
	art.world_texture = texture
	art.icon_texture = texture
	bag.refresh()
	await frames(3)
	check(main.get_node("ItemEffects").left_hand.texture == texture and bag.quick_slots[1].icon == texture, "手持和底栏贴图入口实际生效")
	var before_effects := effect_count
	await use_tap()
	check(items.instances[knife].owner == &"world" and effect_count == before_effects + 1 and count_world(knife) == 1, "小刀E挥砍后脱手，发出一次作用请求")
	check(pickup(knife).get_node("Sprite2D").texture == texture, "地面物品贴图入口实际生效")
	art.hand_texture = null
	art.world_texture = null
	art.icon_texture = null
	var crowbar := give(&"crowbar")
	await use_tap()
	check(items.instances[crowbar].owner == &"inventory", "撬棍前摇期间不提前脱手")
	await frames(60)
	check(items.instances[crowbar].owner == &"world", "撬棍单次E前摇后脱手，不要求持续按键")
	var bottle := give(&"bottle")
	await use_tap()
	check(items.instances[bottle].owner == &"consumed" and last_effect.type_id == &"bottle", "酒瓶投掷消耗一个实例")
	await frames(40)
	check(items.state.item_effects.back().kind == &"glass", "酒瓶实际落地碎裂并保留碎玻璃")
	await near(items.state.item_effects.back().position)
	check(player.injury_level > 0, "玩家踩碎玻璃受到伤势")
	await near(Vector2(30, 520))
	var extinguisher := give(&"extinguisher")
	await hold_e(10)
	check(items.instances[extinguisher].uses_left == 3, "喷射准备未完成不消耗次数")
	for index in range(3):
		await hold_e(40)
	check(items.instances[extinguisher].uses_left == 0 and not use_controller.begin_selected(), "灭火器三次后耗尽且拒绝第四次")
	clear_inventory()
	var spray := give(&"hairspray")
	check(not use_controller.begin_selected(), "没有打火机时发胶不能喷火")
	give(&"lighter", 2)
	inventory.active_id = spray
	await hold_e(40)
	check(items.instances[spray].uses_left == 2 and last_effect.type_id == &"hairspray", "双手分别持发胶和打火机可喷火，消耗发胶一次")
	clear_inventory()
	var rope := give(&"rope")
	check(not use_controller.begin_selected() and items.instances[rope].owner == &"inventory", "机关未接入时明确拒绝并保留绳子")
	use_controller.register_handler(&"rope", func(_context): return false)
	check(use_controller.begin_selected(), "外部机关可通过契约接入长按操作")
	use_controller.release()
	check(items.instances[rope].owner == &"inventory", "外部使用取消不消耗物品")
	clear_inventory()
	# R可在场景交互与手持物之间切换，E不同时触发两者。
	var light := give(&"flashlight")
	await near(world.current_room.get_node("Contents/DeskNote").global_position)
	interaction._select(world.current_room.get_node("Contents/DeskNote"))
	await tap(KEY_R)
	await tap(KEY_E)
	check(not interaction.reading and items.instances[light].enabled, "R选择手持目标后E只用物品，不打开便笺")
	await tap(KEY_R)
	await tap(KEY_E)
	check(interaction.reading, "R切回场景后E只阅读")
	await tap(KEY_ESCAPE)
	clear_inventory()
	var sheet := world.current_room.get_node("Contents/Bedsheet") as HotelInteractable
	await near(sheet.global_position)
	interaction._select(sheet)
	press_e(true)
	await frames(190)
	press_e(false)
	await frames(3)
	check(items.instances[&"sheet_403"].owner == &"consumed" and count_world(&"sheet_403_cloth_0") == 1 and count_world(&"sheet_403_cloth_1") == 1, "双手撕床单产生两个唯一地面布条")
	await travel("ToCorridor")
	await travel("To403")
	check(count_world(&"sheet_403") == 0 and count_world(&"sheet_403_cloth_0") == 1, "来源消耗与产物位置跨房间保留")
	# 钥匙：口袋不行，手持才开门，开门不吃钥匙。
	await travel("ToCorridor")
	# 楼梯行走另由LayoutSmoke验收；此处只测试物品门禁。
	check(world.restore_location(&"corridor_3"), "物品夹具进入实际三楼")
	await frames(4)
	await travel("ToCleaning")
	check(world.current_room.room_id == &"corridor_3", "无钥匙不能进入清洁间")
	await travel("ToStaff")
	var key_node := pickup(&"key_staff")
	await near(key_node.global_position)
	interaction._select(key_node)
	await tap(KEY_E)
	check(inventory.find_slot(&"key_staff") == 0, "钥匙拾取默认放口袋")
	await travel("ToCorridor")
	await travel("ToCleaning")
	check(world.current_room.room_id == &"corridor_3", "钥匙在口袋不能开清洁间")
	items.move_item(0, 1)
	await travel("ToCleaning")
	check(world.current_room.room_id == &"cleaning_room" and inventory.is_held(&"key_staff"), "手持钥匙实际开门且不消耗")
	await capture("formal-cleaning-room")
	bag.open_inventory()
	await capture("formal-item-detail")
	bag.close_inventory()
	await tap(KEY_J)
	check(bag.opened and bag.page == 2 and paused, "J直达笔记分页并暂停游戏")
	await tap(KEY_ESCAPE)
	check(not paused and player.control_enabled, "笔记快捷入口关闭后正确恢复")
	print("ITEMS_COMPLETE_SMOKE: %s (%d checks)" % ["PASS" if failures == 0 else "FAIL", checks])
	quit(0 if failures == 0 else 1)

func give(type_id: StringName, slot: int = 1) -> StringName:
	serial += 1
	var id := StringName("acceptance_" + str(serial))
	items.register_instance(id, type_id, world.current_room.room_id, player.position)
	items.instances[id].owner = &"inventory"
	inventory.insert(id)
	if not items.definition_for(id).two_handed:
		inventory.move_item(inventory.find_slot(id), slot)
	inventory.active_id = id
	return id

func clear_inventory() -> void:
	use_controller.cancel()
	for id in inventory.slots.duplicate():
		if not id.is_empty() and items.instances[id].owner == &"inventory":
			# 测试夹具清理不走正式关键物回溯，否则旧夹具会在下一用例脚下出现。
			items.instances[id].owner = &"consumed"
			items.instances[id].enabled = false
			inventory.remove(id)

func press_e(pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_E
	event.keycode = KEY_E
	event.pressed = pressed
	Input.parse_input_event(event)

func hold_e(count: int) -> void:
	if not inventory.selected_hand_item().is_empty():
		interaction._using_hand_target = true
	press_e(true)
	await frames(count)
	press_e(false)
	await frames(3)

func use_tap() -> void:
	interaction._using_hand_target = true
	await tap(KEY_E)
