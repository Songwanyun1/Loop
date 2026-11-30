extends SceneTree
## 边界验证：物品守恒、原子合成、单尸体、合成品回溯和陷阱条件。
var game: Node
var failures: Array[String] = []
func _initialize() -> void:
	call_deferred("run")
func check(condition: bool, label: String) -> void:
	print("PASS: " if condition else "FAIL: ", label)
	if not condition:
		failures.append(label)
func wait_seconds(seconds: float = 0.1) -> void:
	await create_timer(seconds).timeout
func pickup(id: StringName) -> Node:
	for node in get_nodes_in_group("pickups"):
		if is_instance_valid(node) and node.is_visible_in_tree() and node.item_instance_id == id:
			return node
	return null
func take(id: StringName) -> void:
	var node := pickup(id)
	if node != null:
		node.interact(game.get_node("Player"))
	await process_frame
func audit(label: String) -> void:
	var counts := {}
	for node in get_nodes_in_group("pickups"):
		if node.is_visible_in_tree():
			counts[node.item_instance_id] = counts.get(node.item_instance_id, 0) + 1
	for id in game.get_node("Player/Inventory").unique_items():
		counts[id] = counts.get(id, 0) + 1
	for corpse in game.get_node("CorpseContainer").get_children():
		for id in corpse.item_ids:
			counts[id] = counts.get(id, 0) + 1
	if root.get_node("GameState").get_flag(&"spear_installed"):
		counts[&"spear_01"] = counts.get(&"spear_01", 0) + 1
	var valid := true
	for id in root.get_node("GameState").item_locations:
		var record: Dictionary = root.get_node("GameState").item_locations[id]
		var wanted := 0 if record.owner == "consumed" else 1
		valid = valid and counts.get(id, 0) == wanted
	check(valid, label)
func run() -> void:
	game = load("res://Scenes/Main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await wait_seconds()
	var inv: Node = game.get_node("Player/Inventory")
	var monster: Node = game.get_node("Monster")
	var state: Node = root.get_node("GameState")
	var player: Node = game.get_node("Player")
	var portals_valid := true
	for action in game.interaction.actions.values():
		if action.action == "portal":
			portals_valid = portals_valid and action.get_node_or_null(action.target_anchor) != null
	check(portals_valid, "全部房门和楼梯的静态目标引用有效")
	# 实际编辑走廊门后，室内返回门必须跟随新位置，而非旧的占位标记。
	var moved_door: Node = game.interaction.actions["EnterRoom401"]
	var return_door: Node = game.interaction.actions["ReturnRoom401"]
	var saved_position: Vector2 = moved_door.position
	moved_door.position.x += 30.0
	check(return_door.get_node(return_door.target_anchor) == moved_door, "拖动编辑器房门实例会同步改变返回落点")
	moved_door.position = saved_position
	audit("初始场景中每件物品只有一个实例")
	await take(&"cloth_01")
	await take(&"knife_01")
	await take(&"rod_01")
	check(inv.unique_items().size() == 3, "两个口袋加双手装三件物品")
	var before: Array = inv.slots.duplicate()
	await take(&"crowbar_01")
	check(inv.slots == before and pickup(&"crowbar_01") != null, "双手满时拾取失败，世界物品不丢失")
	check(not inv.move_slot(0, 2) and inv.slots == before, "不能把大件塞入口袋，失败时槽位不变")
	check(not game.crafting.craft(inv, &"spear_01") and inv.slots == before, "配方缺材料时不提前消耗其他物品")
	game.crafting.craft_item(&"boundknife_01")
	check(inv.slots == before, "工作台外不能通过游戏入口合成")
	state.set_flag(&"door_room403", true)
	game.loop.die("验证材料继承", "材料会留在尸体中。")
	await wait_seconds(0.8)
	check(game.world.zone == &"room403" and inv.unique_items().is_empty(), "带材料死亡后仍回到 403 并空手")
	check(game.get_node("CorpseContainer").get_child(0).item_ids.size() == 3, "尸体继承三件物品，大件不因双手复制")
	audit("死亡转移后道具守恒")
	var corpse: Node = game.get_node("CorpseContainer").get_child(0)
	corpse.interact(player)
	check(game.hud.menu_open, "尸体交互打开交换面板")
	game.get_node("HUD/Menu/CorpseItems").get_child(corpse.item_ids.find(&"cloth_01")).pressed.emit()
	check(inv.has_item(&"cloth_01"), "可以只取一件物品")
	game.get_node("HUD").selected_slot = 2
	game.get_node("HUD/Menu/Deposit").pressed.emit()
	check(not inv.has_item(&"cloth_01") and corpse.item_ids.has(&"cloth_01"), "选中的背包物品可以存回尸体")
	game.hud.close_menu()
	audit("尸体和背包双向转移没有复制")
	game.loop.die("未搜完又死亡", "旧尸体消失。")
	await wait_seconds(0.8)
	check(game.get_node("CorpseContainer").get_child_count() == 1 and state.get_flag(&"door_room403"), "单尸体替换且门的状态保留")
	check(pickup(&"cloth_01") != null and pickup(&"knife_01") != null and pickup(&"rod_01") != null, "旧尸体材料全部回原位置")
	audit("材料回溯后仍然只有一个实例")
	await take(&"cloth_01")
	await take(&"knife_01")
	await take(&"rod_01")
	game.crafting.open_workbench(game.interaction.actions["Workbench"])
	game.crafting.craft_item(&"boundknife_01")
	game.crafting.craft_item(&"spear_01")
	game.hud.close_menu()
	check(inv.has_item(&"spear_01"), "回溯材料能正常完成两步合成")
	audit("合成后输入已消耗，只有成品存在")
	game.loop.die("验证成品继承", "长矛还在。")
	await wait_seconds(0.8)
	game.loop.die("成品未取又死亡", "长矛回工作台。")
	await wait_seconds(0.8)
	check(pickup(&"spear_01") != null and pickup(&"cloth_01") == null and pickup(&"knife_01") == null and pickup(&"rod_01") == null, "遗失成品回工作台，原材料不会再次刷新")
	audit("成品回溯不会复活原材料")
	await take(&"spear_01")
	game.mechanisms.install_spear(game.mechanisms.trap_action)
	audit("安装把成品从背包转到机关")
	check(state.get_flag(&"spear_installed") and inv.unique_items().is_empty(), "长矛安装状态保留且腾出双手")
	game.world.zone = &"floor3"
	monster.current_zone = &"floor3"
	monster.current_state = monster.State.PATROL
	check(not game.mechanisms.check_spear_hit(700, 500) and game.mechanisms.safe_time == 0.0, "巡逻经过陷阱不会误触发贯穿")
	monster.current_state = monster.State.CHARGE
	monster.direction = 1.0
	check(not game.mechanisms.check_spear_hit(500, 700) and game.mechanisms.safe_time == 0.0, "从错误方向经过不能触发长矛")
	await take(&"crowbar_01")
	game.mechanisms.try_exit()
	check(not game.mechanisms.exit_working, "只有撬棍、没有安全时间不能通关")
	monster.current_state = monster.State.CHARGE
	monster.direction = -1.0
	game.mechanisms.safe_duration = 0.5
	check(game.mechanisms.check_spear_hit(700, 500), "正确冲锋方向跨过矛尖触发贯穿")
	check(game.mechanisms.safe_time > 0.0 and not monster.visible, "怪物退场并开启限时窗口")
	game.crafting.open_workbench(game.interaction.actions["Workbench"])
	await wait_seconds(0.7)
	check(game.mechanisms.safe_time > 0.0, "面板打开期间暂停安全时间")
	game.hud.close_menu()
	await wait_seconds(0.7)
	check(game.mechanisms.safe_time == 0.0 and monster.visible and state.get_flag(&"spear_installed"), "窗口过期怪物恢复，安装的长矛仍在")
	game.mechanisms.safe_duration = 5.0
	game.mechanisms.distract_monster(game.interaction.actions["Radio3"])
	monster.protect_entry()
	await wait_seconds(0.3)
	check(monster.global_position.x == 1150.0 and monster.charge_pending, "转场保护同样暂停正在准备的冲锋")
	monster.attack_grace = 0.0
	await wait_seconds(4.1)
	check(not monster.charge_pending and not monster.visible, "过期后仍可再次用同一陷阱贯穿")
	game.loop.die("验证机关持久化", "安装不会重置。")
	await wait_seconds(0.8)
	check(game.world.zone == &"room403" and game.mechanisms.safe_time == 0.0 and state.get_flag(&"spear_installed"), "死亡回 403，安全时间清零但长矛安装保留")
	audit("完整死亡与机关循环后所有物品仍然守恒")
	print("ITEM AND TRAP RESULT: ", "PASS" if failures.is_empty() else "FAIL", " (", failures.size(), " failures)")
	quit(0 if failures.is_empty() else 1)

