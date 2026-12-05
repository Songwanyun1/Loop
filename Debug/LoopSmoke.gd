extends SceneTree

## 第八系统集成验收：真实界面输入、连续死亡、物品归属、设备跨区、磁盘及重启恢复。
var main: Node
var loop: Node
var state: Node
var items: Node
var world: Node
var player: CharacterBody2D
var bag: CanvasLayer
var interaction: Node
var checks: int = 0
var failures: int = 0
var noises: Array = []
var serial: int = 0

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
	loop = main.get_node("LoopController")
	state = root.get_node("GameState")
	items = main.get_node("ItemWorldController")
	world = main.get_node("WorldController")
	player = main.get_node("Player")
	bag = main.get_node("InventoryWindow")
	interaction = main.get_node("InteractionController")
	loop.clock.set_physics_process(false)
	loop.saves.path = "user://loop-system8-acceptance.json"
	items.noise_emitted.connect(func(room_id, point, _strength, kind): noises.append({"room": room_id, "position": point, "kind": kind}))
	await frames(5)
	if "--restart-read" in OS.get_cmdline_user_args():
		await verify_restart()
		finish()
		return
	check(loop.saves.validate(loop.snapshot()), "初始完整快照通过验证：" + loop.saves.last_error)
	check(state.loop_number == 1 and state.time_scale == 5 and state.total_seconds == 0, "新局轮次和5倍时钟初始化")
	var random: Dictionary = state.random_results.duplicate(true)
	loop.clock.advance(180)
	check(loop.clock.display_time() == "20:15" and loop.clock.display_time(true) == "20:15", "现实180秒使两只钟面推进15分钟")
	await tap(KEY_TAB)
	var stopped: float = state.total_seconds
	loop.clock.advance(10)
	check(paused and state.total_seconds == stopped, "Tab暂停冻结双时钟")
	await tap(KEY_ESCAPE)
	check(not paused and player.control_enabled, "背包关闭恢复操作")
	var reading_target: Node = world.current_room.get_node("Contents/DeskNote")
	await near(reading_target.global_position)
	interaction._select(reading_target)
	await tap(KEY_E)
	loop.clock.advance(10)
	check(interaction.reading and paused and state.total_seconds == stopped, "阅读窗口暂停世界及双时钟")
	await tap(KEY_TAB)
	check(not bag.opened and interaction.reading, "阅读时Tab不叠加模态界面")
	await tap(KEY_ESCAPE)
	check(not paused and player.control_enabled, "阅读关闭解除自身暂停")
	await tap(KEY_ESCAPE)
	check(loop.window.mode == "menu" and paused, "Esc打开可操作暂停菜单")
	await capture("pause-menu")
	await tap(KEY_ESCAPE)
	check(loop.window.mode.is_empty() and not paused, "Esc关闭菜单")
	# 定时器：真实E入口、Enter确认、暂停、跨房间声源。
	await collect(&"alarm_403")
	items.inventory.move_item(items.inventory.find_slot(&"alarm_403"), 1)
	await near(Vector2(700, 520))
	interaction._using_hand_target = true
	await tap(KEY_E)
	check(loop.window.mode == "alarm" and paused, "手持闹钟E打开定时窗口并暂停")
	await capture("alarm-setting")
	loop.window.alarm_value.value = 8
	await tap(KEY_ENTER)
	check(not paused and items.instances[&"alarm_403"].alarm_phase == "countdown", "Enter确认8秒定时后恢复世界")
	loop.clock.advance(7)
	check(items.instances[&"alarm_403"].alarm_phase == "countdown" and is_equal_approx(items.instances[&"alarm_403"].alarm_left, 1), "8秒定时不受5倍钟面倍率影响")
	loop.clock.advance(1)
	check(items.instances[&"alarm_403"].alarm_phase == "ringing" and is_equal_approx(items.instances[&"alarm_403"].alarm_left, 20), "倒计时结束进入20秒响铃")
	check(world.restore_location(&"room_405", Vector2(500, 520)), "恢复入口可进入405测试设备跨区")
	await frames(4)
	check(items.drop_item(&"alarm_403"), "同一闹钟放在405")
	var alarm_position: Vector2 = items.instances[&"alarm_403"].position
	check(world.restore_location(&"room_403", Vector2(700, 520)), "离开405卸载房间")
	await frames(4)
	noises.clear()
	loop.clock.advance(2)
	check(not noises.is_empty() and noises.back().room == &"room_405" and noises.back().position == alarm_position, "405未加载时闹钟仍发出正确房间和位置的声源")
	await tap(KEY_TAB)
	loop.clock.advance(2)
	check(is_equal_approx(items.instances[&"alarm_403"].alarm_left, 18), "暂停同时冻结响铃剩余时长")
	await tap(KEY_ESCAPE)
	loop.clock.advance(18)
	check(items.instances[&"alarm_403"].alarm_phase == "idle", "20秒后自动停止响铃")
	# 三轮死亡，旧尸体普通资源销毁，关键物回原位，已取出的物品不受影响。
	await collect(&"flashlight_403")
	var knife := give(&"knife", 1)
	var medicine := give(&"painkillers", 3)
	items.consume(medicine)
	var cloth := give(&"cloth", 3)
	check(items.consume_charge(&"alarm_403") == true, "无限使用设备不减少次数")
	state.set_puzzle_solved(&"test_photo")
	state.world_flags["test_rope_hung"] = true
	state.set_passage_state(&"door_403", 1)
	var before_time: float = state.total_seconds
	check(loop.clock.arm(&"alarm_403", 8), "死亡前重新设置闹钟")
	check(loop.request_death(&"door_403"), "接收死亡请求")
	check(not loop.request_death(&"monster"), "同帧重复死亡不会重复结算")
	await finish_death()
	check(state.loop_number == 2 and world.current_room.room_id == &"room_403" and player.injury_level == 0 and player.control_enabled, "死亡回403完好重生，只增加一轮")
	check(state.loop_seconds == 0 and state.total_seconds == before_time, "死亡仅清零本轮时间，累计时间不变")
	check(items.inventory.slots == [&"", &"", &"", &""], "重生四格为空")
	check(items.instances[knife].owner == &"corpse" and items.instances[cloth].owner == &"corpse", "随身关键与普通物品转入新尸体")
	check(items.instances[medicine].owner == &"consumed", "死亡不补充已消耗药物")
	check(not items.has_record(&"pager") and not items.has_record(&"card_402"), "BP机与房卡死亡后失去随身资格")
	for id in [&"flashlight_403", &"alarm_403"]:
		check(items.instances[id].owner == &"world" and items.instances[id].room_id == &"room_403" and count_pickups(id) == 1, "特殊道具回403且只生成一个：" + str(id))
	check(items.instances[&"alarm_403"].alarm_phase == "idle" and items.instances[&"alarm_403"].alarm_left == 0, "死亡取消闹钟任务")
	check(state.puzzle_flags[&"test_photo"] and state.world_flags.test_rope_hung and state.get_passage_state(&"door_403") == 1, "谜题、世界变化和通行状态跨轮保留")
	check(state.random_results == random, "死亡不重新抽取本局随机结果")
	check(state.death_memories.size() == 1 and state.has_evidence(&"death_door_403_room_403"), "死亡提示立即永久进入调查笔记")
	check(count_corpses() == 1, "当前房间只生成一具尸体")
	check(not loop.take_from_corpse(1), "未打开尸体界面不能远程取物")
	await near(state.corpse.position)
	var body = corpse_node()
	check(interaction.try_interact(body) and loop.window.mode == "corpse" and paused, "真实尸体交互打开双四格界面并暂停")
	check(loop.saves.validate(loop.snapshot()), "尸体状态可保存且归属完整：" + loop.saves.last_error)
	await capture("corpse-inventory")
	check(loop.window.corpse_view != null and loop.window.corpse_view.get_node("Columns/PlayerColumn/PlayerHeading").text == "随身物品" and loop.window.corpse_view.get_node("Columns/CorpseColumn/CorpseHeading").text == "尸体遗留", "尸体界面由可编辑场景提供两栏布局")
	var transfer := {"window": loop.window, "side": 1, "index": 1, "record_id": &"", "id": knife}
	check(loop.move_corpse_drag(transfer, 0, 1, false) and items.instances[knife].owner == &"inventory", "拖动物品从尸体格取回随身物品")
	check(not loop.take_from_corpse(1), "同一物品不能重复取回")
	var pager_record := &"initial_pager"
	transfer = {"window": loop.window, "side": 1, "index": -1, "record_id": pager_record, "id": pager_record}
	check(loop.move_corpse_drag(transfer, 0, 0, true) and items.has_record(&"pager") and items.instances[cloth].owner == &"corpse", "拖动BP机到随身记录区恢复持有资格")
	var card_record := &"initial_card_402"
	transfer = {"window": loop.window, "side": 1, "index": -1, "record_id": card_record, "id": card_record}
	check(loop.move_corpse_drag(transfer, 0, 0, true) and items.has_record(&"card_402"), "拖动房卡到随身记录区恢复持有资格")
	loop.window.close_window()
	await tap(KEY_TAB)
	bag.show_page(2)
	check(bag.notes.get_child_count() >= 2 and state.evidence_content.has(&"death_door_403_room_403"), "Tab笔记中可回看永久死亡提示")
	await click(find_button(bag.notes, "死亡记忆"))
	check("先观察猫眼" in bag.note_body.text, "鼠标点击死亡笔记可回看完整提示")
	await capture("death-notebook")
	await tap(KEY_ESCAPE)
	check(items.drop_item(knife), "已从尸体取出的小刀放到地面")
	var knife_position: Vector2 = items.instances[knife].position
	await tap(KEY_K)
	await finish_death()
	check(state.loop_number == 3 and count_corpses() == 1, "K真实输入触发下一轮，场上仍仅一具尸体")
	check(items.instances[cloth].owner == &"destroyed", "旧尸体中普通资源永久销毁")
	check(items.instances[knife].owner == &"world" and items.instances[knife].position == knife_position, "已取出并落地的物品不随旧尸体清理")
	check(state.death_memories.size() == 2, "新旧死亡提示同时保留")
	check(state.corpse.cause == &"debug" and state.corpse.whisper != state.death_memories[&"death_door_403_room_403"].body, "新尸体只描述本次死亡")
	await tap(KEY_K)
	await finish_death()
	check(state.loop_number == 4 and items.instances[&"initial_pager"].owner == &"world" and items.instances[&"initial_card_402"].owner == &"world", "未取回的BP机房卡在旧尸体清理时回原位")
	check(count_pickups(&"initial_card_402") == 1 and count_pickups(&"initial_pager") == 1, "关键记录回位不复制")
	check(state.death_memories.size() == 2, "相同死因同地点记忆去重，已获提示不丢失")
	# 尸体交换与双手物品：失败不部分提交。
	check(loop.new_game(), "新游戏入口可以重建初始局")
	loop.clock.set_physics_process(false)
	check(state.loop_number == 1 and state.corpse.is_empty() and state.death_memories.is_empty() and state.total_seconds == 0, "新游戏清理轮次、尸体、记忆与时钟")
	var spear := give(&"spear_wood")
	var ordinary := give(&"cloth", 0)
	check(loop.request_death(&"monster"), "双手物品死亡请求成功")
	await finish_death()
	await near(state.corpse.position)
	check(loop.window.open_corpse(), "打开双手物品尸体")
	var own_a := give(&"bandage", 1)
	var own_b := give(&"lighter", 2)
	var snap_slots: Array = items.inventory.slots.duplicate()
	var snap_dead: Array = state.corpse.slots.duplicate()
	check(not loop.take_from_corpse(1) and items.inventory.slots == snap_slots and state.corpse.slots == snap_dead, "双手不足时取长矛失败，不改两边数据")
	check(not loop.exchange_corpse(1, 1) and items.inventory.slots == snap_slots, "只释放一只手不能交换双手物品，失败不吞材料")
	check(loop.exchange_corpse(1, 0) and items.instances[own_a].owner == &"corpse" and items.instances[ordinary].owner == &"inventory", "选中小件可完整双向交换")
	check(loop.put_in_corpse(items.inventory.find_slot(own_b)), "可把自己的物品存入尸体")
	check(not loop.put_in_corpse(items.inventory.find_slot(ordinary)), "尸体已满时拒绝存入，不覆盖已有物品")
	check(items.inventory.move_item(items.inventory.find_slot(ordinary), 0), "主动把手中布条移入口袋，腾空双手")
	check(loop.take_from_corpse(2) and items.inventory.slots[1] == spear and items.inventory.slots[2] == spear, "从尸体右手格取回长矛，仍是同一双手实例")
	check(loop.saves.validate(loop.snapshot()), "交换完成后保存验证通过：" + loop.saves.last_error)
	loop.window.close_window()
	check(not loop.window.open_corpse(), "双手占满不能首次触碰尸体")
	# 合成材料归属及关键回溯的后续系统契约。
	items.drop_item(spear)
	await frames(3)
	check(loop.new_game(), "重建合成契约测试新局")
	var material := give(&"knife", 1)
	var cloth_material := give(&"cloth", 2)
	var product := register_world(&"bound_knife")
	check(items.bind_materials(product, [material, cloth_material]), "关键材料可绑定成品，不直接销毁来源")
	var pole := register_world(&"beam")
	var product2 := register_world(&"spear_wood")
	check(items.bind_materials(product2, [product, pole]), "支持关键部件继续绑定到长矛成品")
	check(not items.bind_materials(material, [product2]), "拒绝循环材料归属")
	check(items.is_critical(product2), "包含关键材料的成品可识别为关键道具")
	items.instances[product2].owner = &"inventory"
	items.inventory.insert(product2)
	check(loop.request_death(&"monster"), "合成成品可随死亡遗留")
	await finish_death()
	check(loop.request_death(&"debug"), "再次死亡清理成品所在旧尸体")
	await finish_death()
	check(items.instances[product2].owner == &"world" and items.instances[material].owner == &"component" and items.instances[product].owner == &"component", "关键成品回位，嵌套材料仍归成品，不复制小刀")
	check(loop.saves.validate(loop.snapshot()), "嵌套材料归属可通过存档校验：" + loop.saves.last_error)
	# JSON保存、损坏拒绝、备份恢复、字段恶意/错误输入。
	await verify_save()
	await verify_edges()
	# 独立进程读取此快照，验证不依赖内存状态。
	loop.saves.path = "user://loop-system8-restart.json"
	give(&"crowbar")
	give(&"cloth", 0)
	check(loop.save_now(), "写出供下一独立进程恢复的完整存档")
	finish()

func verify_save() -> void:
	var day: int = state.random_results.registration_day
	loop.clock.advance(12)
	var record := register_world(&"extinguisher")
	items.instances[record].uses_left = 1
	state.set_puzzle_solved(&"acceptance_lock")
	state.world_flags["progress_2f"] = 0.4
	check(loop.clock.arm(&"alarm_403", 8), "存档前设置闹钟")
	world.restore_location(&"room_405", Vector2(800, 520))
	await frames(3)
	player.facing_direction = -1
	player.injury_level = 1
	var time: float = state.total_seconds
	check(loop.save_now(), "完整状态写入JSON：" + loop.saves.last_error)
	var data: Dictionary = loop.saves.read_file(loop.saves.path)
	check(not data.is_empty() and data.player_record.position is Vector2, "JSON编码与解码恢复Vector2坐标")
	if data.is_empty():
		return
	var invalid: Dictionary = data.duplicate(true)
	invalid.player_record.room_id = "missing_room"
	check(not loop.saves.validate(invalid), "拒绝不存在的存档房间")
	invalid = data.duplicate(true)
	invalid.item_slots = "broken"
	check(not loop.saves.validate(invalid), "拒绝错误槽位类型，不产生脚本异常")
	invalid = data.duplicate(true)
	invalid.time_scale = -1
	check(not loop.saves.validate(invalid), "拒绝非法时间倍率")
	invalid = data.duplicate(true)
	invalid.random_results.candidate = 99
	check(not loop.saves.validate(invalid), "拒绝非法随机候选")
	invalid = data.duplicate(true)
	invalid.item_instances[record].uses_left = 999
	check(not loop.saves.validate(invalid), "拒绝错误消耗次数")
	invalid = data.duplicate(true)
	invalid.item_instances[record].type_id = "missing_type"
	check(not loop.saves.validate(invalid), "拒绝未知物品类型")
	invalid = data.duplicate(true)
	invalid.save_version = 99
	check(not loop.saves.validate(invalid), "拒绝不支持的存档版本")
	for index in range(16):
		invalid = data.duplicate(true)
		invalid.random_results.candidate = index
		invalid.random_results.room_id = ["room_403", "room_401", "room_402", "room_405", "room_301", "staff_room", "cleaning_room", "dining_room"][index / 2]
		invalid.random_results.furniture_index = index % 2
		check(loop.saves.validate(invalid), "16个固定藏点均可保存：" + str(index))
	check(loop.save_now() and FileAccess.file_exists(loop.saves.path + ".bak"), "再次保存建立有效备份")
	state.random_results.registration_day = 28 if day != 28 else 1
	state.total_seconds += 1000
	items.instances[record].uses_left = 0
	world.restore_location(&"room_403")
	check(loop.load_game(), "读取JSON存档成功")
	check(world.current_room.room_id == &"room_405" and player.position == Vector2(800, 520) and player.facing_direction == -1 and player.injury_level == 1, "恢复原房间、位置、朝向和伤势")
	check(state.total_seconds == time and state.random_results.registration_day == day and items.instances[record].uses_left == 1, "读档恢复累计时间、固定随机结果与剩余次数")
	check(state.puzzle_flags[&"acceptance_lock"] and state.world_flags.progress_2f == 0.4, "读档保留谜题完成和机关进度")
	check(items.instances[&"alarm_403"].alarm_phase == "countdown" and items.instances[&"alarm_403"].alarm_left == 8, "读档恢复剩余倒计时，不按离线时间推进")
	var file := FileAccess.open(loop.saves.path, FileAccess.WRITE)
	file.store_string("{broken")
	file.close()
	check(loop.load_game() and loop.saves.recovered_backup, "主档损坏自动从有效备份恢复")
	var original_path: String = loop.saves.path
	loop.saves.path = "user://missing-loop-directory/save.json"
	check(not loop.save_now() and FileAccess.file_exists(original_path + ".bak"), "写入失败保留旧档并报告失败")
	loop.saves.path = original_path
	check(loop.save_now(), "损坏主档不污染备份，可重新保存有效主档")
	# 自动保存只在完整事务后提交；暂停阅读中的证据同样能落盘。
	loop.autosave_enabled = true
	world.restore_location(&"room_403", Vector2(730, 520))
	await frames(3)
	await tap(KEY_E)
	await frames(4)
	check(interaction.reading and not loop.saves.read_file(loop.saves.path).is_empty(), "暂停阅读发现证据时仍能完成自动保存")
	await tap(KEY_ESCAPE)
	check(loop.request_death(&"fall"), "自动保存启用时可正常死亡")
	await finish_death()
	await frames(4)
	data = loop.saves.read_file(loop.saves.path)
	check(not data.is_empty() and data.loop_number == state.loop_number and data.player_record.room_id == "room_403", "自动保存记录完整重生后的状态")
	loop.autosave_enabled = false
	check(loop.saves.validate(loop.snapshot()), "最终完整状态校验通过")

func verify_restart() -> void:
	loop.saves.path = "user://loop-system8-restart.json"
	var before: Dictionary = loop.saves.read_file(loop.saves.path)
	check(not before.is_empty(), "独立进程读取上次运行写出的存档")
	check(loop.load_game(), "全新内存进程可恢复上一进程进度")
	check(state.loop_number == int(before.loop_number) and state.total_seconds == before.total_seconds and state.random_results == before.random_results, "跨进程轮次、累计时间和随机结果一致")
	check(state.corpse == before.corpse and state.death_memories == before.death_memories and state.puzzle_flags == before.puzzle_flags, "跨进程尸体、死亡记忆和谜题一致")
	check(JSON.stringify(loop.saves.encode(items.instances)) == JSON.stringify(loop.saves.encode(before.item_instances)) and JSON.stringify(loop.saves.encode(items.inventory.slots)) == JSON.stringify(before.item_slots), "跨进程全部物品实例及槽位一致")
	check(items.inventory.slots[1] == items.inventory.slots[2] and items.definition_for(items.inventory.slots[1]).two_handed and not items.inventory.slots[0].is_empty(), "跨进程恢复双手物品与口袋物品，未重复生成")
	check(loop.new_game() and state.loop_number == 1 and state.death_memories.is_empty(), "读档后仍能开始新游戏")

func verify_edges() -> void:
	loop.new_game()
	loop.clock.set_physics_process(true)
	var start: float = state.total_seconds
	await frames(60)
	check(state.total_seconds - start >= 0.95 and state.total_seconds - start <= 1.1, "真实物理帧推进实际秒数，钟面倍率另算")
	await tap(KEY_TAB)
	start = state.total_seconds
	await frames(15)
	check(state.total_seconds == start, "实际物理帧在背包暂停时不推进")
	check(loop.request_death(&"debug"), "背包暂停中收到死亡仍能统一关闭界面")
	await finish_death()
	check(not paused and not bag.opened and not loop.player.dead and player.control_enabled, "背包中死亡后不残留暂停和操作锁")
	loop.clock.set_physics_process(false)
	await near(world.current_room.get_node("Contents/DeskNote").position)
	interaction._select(world.current_room.get_node("Contents/DeskNote"))
	await tap(KEY_E)
	check(interaction.reading and paused, "建立阅读中死亡的实际输入场景")
	check(loop.request_death(&"injury"), "阅读暂停中死亡可以结算")
	await finish_death()
	check(not interaction.reading and not paused and not main.get_node("HUD/ReadingWindow").visible, "阅读中死亡后窗口、暂停与输入锁全部恢复")
	var number: int = state.loop_number
	player.apply_injury(3)
	await finish_death()
	check(state.loop_number == number + 1 and player.injury_level == 0, "玩家致命伤通过统一死亡信号进入循环")
	# 真实门转场期间拒绝死亡/存档，确保两条异步流程不会同时覆盖房间。
	var door = world.current_room.get_node("Passages/ToCorridor")
	await near(door.position)
	interaction._select(door)
	await tap(KEY_E)
	check(world.transitioning and not loop.request_death(&"debug") and not loop.save_now(), "真实转场期间拒绝死亡和不完整快照保存")
	for index in range(100):
		if not world.transitioning:
			break
		await frames(1)
	check(world.current_room.room_id == &"corridor_4" and player.control_enabled and not loop.busy, "拒绝并发请求后转场正常完成")
	loop.clock.advance(10)
	var copy: Dictionary = loop.snapshot()
	var path: String = loop.saves.path
	loop.saves.path = "user://loop-system8-invalid.json"
	for suffix in ["", ".bak"]:
		var bad := FileAccess.open(loop.saves.path + suffix, FileAccess.WRITE)
		bad.store_string("{}")
		bad.close()
	check(not loop.load_game() and JSON.stringify(loop.saves.encode(copy)) == JSON.stringify(loop.saves.encode(loop.snapshot())), "主档与备份都无效时拒绝读取且当前进度不变")
	loop.saves.path = path
	# 关键道具直接误消耗也不能永久丢失。
	var critical := give(&"knife", 1)
	check(items.consume(critical) and items.instances[critical].owner == &"world", "关键物品误消耗立即回位，不需要等下一次死亡")
	# 从菜单真实点击保存与读档。
	await tap(KEY_ESCAPE)
	await click(find_button(loop.window.content, "保存游戏"))
	check(not loop.saves.read_file(path).is_empty() and loop.window.mode == "menu", "鼠标点击菜单保存游戏可实际写盘")
	await click(find_button(loop.window.content, "读取存档"))
	check(loop.window.mode.is_empty() and not paused and player.control_enabled, "鼠标点击读取存档恢复世界操作")
	# 调试自动存档事件由世界完成信号触发，读取的是完整落点。
	loop.autosave_enabled = true
	await near(world.current_room.get_node("Passages/To403").position)
	interaction._select(world.current_room.get_node("Passages/To403"))
	await tap(KEY_E)
	for index in range(100):
		if not world.transitioning:
			break
		await frames(1)
	await frames(4)
	var data: Dictionary = loop.saves.read_file(path)
	check(not data.is_empty() and data.player_record.room_id == "room_403", "真实换房完成后自动保存正确房间与落点")
	state.set_puzzle_solved(&"auto_test_lock")
	await frames(3)
	data = loop.saves.read_file(path)
	check(data.puzzle_flags.get("auto_test_lock", false), "谜题完成接口触发自动保存")
	loop.autosave_enabled = false
	# 真实拖拽中死亡，验证GUI取消通知不会把重生前的输入锁恢复错。
	var dragging_item := give(&"cloth", 0)
	var drag_start: Vector2 = bag.quick_slots[0].get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = drag_start
	motion.global_position = drag_start
	Input.parse_input_event(motion)
	var down := InputEventMouseButton.new()
	down.position = drag_start
	down.global_position = drag_start
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	Input.parse_input_event(down)
	await frames(3)
	motion = InputEventMouseMotion.new()
	motion.position = drag_start + Vector2(35, -35)
	motion.global_position = motion.position
	motion.relative = Vector2(35, -35)
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(motion)
	await frames(4)
	check(bag.dragging and root.gui_is_dragging(), "建立真实底栏拖拽中的死亡场景")
	check(loop.request_death(&"debug"), "拖拽中可接收死亡")
	await finish_death()
	down.pressed = false
	Input.parse_input_event(down)
	await frames(3)
	check(not bag.dragging and not root.gui_is_dragging() and not paused and player.control_enabled and items.instances[dragging_item].owner == &"corpse", "死亡取消拖拽且物品只进入尸体，不重复丢地或恢复错误锁")
	await collect(&"alarm_403")
	items.inventory.move_item(items.inventory.find_slot(&"alarm_403"), 1)
	await near(Vector2(700, 520))
	interaction._using_hand_target = true
	await tap(KEY_E)
	check(loop.window.mode == "alarm" and paused, "建立闹钟设置中死亡场景")
	check(loop.request_death(&"debug"), "闹钟窗口中死亡可结算")
	await finish_death()
	check(loop.window.mode.is_empty() and not paused and items.instances[&"alarm_403"].alarm_phase == "idle", "死亡关闭闹钟设置，不提交旧任务")
	await near(Vector2(30, 520))
	var healing := give(&"painkillers", 1)
	player.apply_injury()
	await frames(3)
	var press := InputEventKey.new()
	press.physical_keycode = KEY_E
	press.keycode = KEY_E
	press.pressed = true
	Input.parse_input_event(press)
	await frames(30)
	check(interaction.item_use.active_id == healing, "建立正在长按用药的死亡场景")
	check(loop.request_death(&"monster"), "使用中死亡可结算")
	await finish_death()
	press.pressed = false
	Input.parse_input_event(press)
	await frames(3)
	check(interaction.item_use.active_id.is_empty() and items.instances[healing].owner == &"corpse" and player.injury_level == 0, "死亡取消用药不补交消耗，重生后药物仍在尸体")
	var before_debug: int = state.loop_number
	await tap(KEY_F8)
	check(not loop.busy and state.loop_number == before_debug, "游戏不再绑定编辑器停止快捷键F8")
	var repeated := InputEventKey.new()
	repeated.physical_keycode = KEY_K
	repeated.keycode = KEY_K
	repeated.pressed = true
	repeated.echo = true
	Input.parse_input_event(repeated)
	await frames(3)
	check(not loop.busy and state.loop_number == before_debug, "K长按重复事件不会重复触发死亡")
	await tap(KEY_ESCAPE)
	check(find_button(loop.window.content, "测试死亡 [K]") == null, "正式暂停菜单不展示调试死亡按钮")
	check(loop.request_death(&"debug"), "调试夹具仍可通过统一入口验证菜单中死亡")
	await finish_death()
	check(state.loop_number == before_debug + 1 and loop.window.mode.is_empty() and not paused and player.control_enabled, "暂停菜单中死亡后正常重生，窗口和暂停均恢复")

func collect(id: StringName) -> void:
	var pickup: Node
	for node in world.current_room.get_node("Contents").get_children():
		if "instance_id" in node and node.instance_id == id and not node.is_queued_for_deletion():
			pickup = node
	if pickup == null:
		check(false, "拾取对象存在：" + str(id))
		return
	await near(pickup.position)
	check(interaction.try_interact(pickup), "真实交互拾取：" + str(id))
	await frames(3)

func give(type_id: StringName, slot: int = 1) -> StringName:
	var id := register_world(type_id)
	items.instances[id].owner = &"inventory"
	check(items.inventory.insert(id), "安排测试携带物：" + str(type_id))
	if not items.definition_for(id).two_handed:
		items.inventory.move_item(items.inventory.find_slot(id), slot)
	return id

func register_world(type_id: StringName) -> StringName:
	serial += 1
	var id := StringName("loop_test_" + str(serial))
	items.register_instance(id, type_id, world.current_room.room_id, Vector2(600, world.current_room.floor_y))
	return id

func corpse_node() -> Node:
	for child in world.current_room.get_node("Contents").get_children():
		if child.get_script() == load("res://Scripts/Loop/Corpse.gd"):
			return child
	return null

func count_corpses() -> int:
	var count := 0
	for child in world.current_room.get_node("Contents").get_children():
		if child.get_script() == load("res://Scripts/Loop/Corpse.gd"):
			count += 1
	return count

func count_pickups(id: StringName) -> int:
	var count := 0
	for child in world.current_room.get_node("Contents").get_children():
		if "instance_id" in child and child.instance_id == id and not child.is_queued_for_deletion():
			count += 1
	return count

func near(point: Vector2) -> void:
	player.place_in_room(world.current_room.to_global(point), world.current_room.get_camera_bounds())
	await frames(5)

func find_button(parent: Node, text: String) -> Button:
	for child in parent.get_children():
		if child is Button and text in child.text:
			return child
		var found := find_button(child, text)
		if found != null:
			return found
	return null

func click(button: Button) -> void:
	if button == null:
		check(false, "目标界面按钮存在")
		return
	await frames(2)
	var point := button.get_global_rect().get_center()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		Input.parse_input_event(event)
		await frames(2)

func finish_death() -> void:
	for index in range(120):
		await frames(1)
		if not loop.busy:
			await frames(4)
			return
	check(false, "死亡流程必须在有限帧内完成")

func frames(count: int) -> void:
	for index in range(count):
		await physics_frame
		await process_frame

func tap(key: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
		await frames(2)

func capture(label: String) -> void:
	if "--capture-loop-test" not in OS.get_cmdline_user_args():
		return
	await RenderingServer.frame_post_draw
	var path := "res://.godot/loop-" + label + ".png"
	check(root.get_texture().get_image().save_png(path) == OK, "渲染截图：" + label)

func check(ok: bool, description: String) -> void:
	checks += 1
	if ok:
		print("PASS: ", description)
	else:
		failures += 1
		push_error("FAIL: " + description)

func finish() -> void:
	print("LOOP_SMOKE: %s (%d checks)" % ["PASS" if failures == 0 else "FAIL", checks])
	quit(0 if failures == 0 else 1)
