extends "res://Debug/LoopStartupSmoke.gd"
const MONSTER_SAVE = "user://monster_startup_smoke.json"
func run() -> void:
	root.size = Vector2i(1280, 720)
	var write := "--write" in OS.get_cmdline_user_args()
	if write:
		for suffix in ["", ".bak", ".tmp"]:
			if FileAccess.file_exists(MONSTER_SAVE + suffix): DirAccess.remove_absolute(MONSTER_SAVE + suffix)
	var before := FileAccess.get_file_as_string(MONSTER_SAVE) if FileAccess.file_exists(MONSTER_SAVE) else ""
	main = load("res://Scenes/Main.tscn").instantiate()
	main.save_path = MONSTER_SAVE
	root.add_child(main)
	loop = main.get_node("LoopController")
	var monsters: Node = main.get_node("MonsterController")
	await frames(8)
	if write:
		await click(find_button(loop.window.content, "开始新游戏"))
		await click(find_button(loop.window.content, "确认开始新游戏"))
		check(FileAccess.file_exists(MONSTER_SAVE) and not monsters.record.is_empty(), "正式新局包含怪物记录")
		monsters.set_physics_process(false)
		monsters.record.mode = "cooldown"
		monsters.record.timer = 10.0
		check(loop.save_now(), "写入怪物剩余冷却")
		print("MONSTER_STARTUP_WRITE: %s (%d checks)" % ["PASS" if failures == 0 else "FAIL", checks])
		quit(0 if failures == 0 else 1)
		return
	check(loop.window._startup and paused, "含怪物的游戏仍先等待继续或新局")
	var monster_before: Dictionary = monsters.record.duplicate(true)
	await frames(30)
	check(FileAccess.get_file_as_string(MONSTER_SAVE) == before and monsters.record == monster_before, "启动选择期间不改旧档或推进怪物")
	await click(find_button(loop.window.content, "继续存档"))
	check(monsters.record.mode == "cooldown" and monsters.record.timer > 9.5 and not paused, "实际点击继续恢复冷却，不计离线时间")
	monsters.set_physics_process(false)
	var bad: Dictionary = loop.snapshot().duplicate(true)
	bad.world_flags.monster.x = INF
	check(not loop.saves.validate(bad), "非有限怪物位置拒绝读入")
	check(loop.new_game(), "正式新局入口可重置怪物")
	check(monsters.record.mode == "patrol" and monsters.record.room == "corridor_4" and loop.player.control_enabled, "新游戏重新建立403门外巡逻状态")
	print("MONSTER_STARTUP_CONTINUE: %s (%d checks)" % ["PASS" if failures == 0 else "FAIL", checks])
	quit(0 if failures == 0 else 1)
