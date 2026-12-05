extends "res://Debug/LoopStartupSmoke.gd"
const MAINLINE_SAVE = "user://mainline_startup_smoke.json"

func run() -> void:
	root.size = Vector2i(1280, 720)
	var write := "--write" in OS.get_cmdline_user_args()
	if write:
		for suffix in ["", ".bak", ".tmp"]:
			if FileAccess.file_exists(MAINLINE_SAVE + suffix):
				DirAccess.remove_absolute(MAINLINE_SAVE + suffix)
	var before := FileAccess.get_file_as_string(MAINLINE_SAVE) if FileAccess.file_exists(MAINLINE_SAVE) else ""
	main = load("res://Scenes/Main.tscn").instantiate()
	main.monster_enabled = false
	main.save_path = MAINLINE_SAVE
	root.add_child(main)
	loop = main.get_node("LoopController")
	await frames(10)
	if write:
		await click(find_button(loop.window.content, "开始新游戏"))
		await click(find_button(loop.window.content, "确认开始新游戏"))
		check(FileAccess.file_exists(MAINLINE_SAVE), "启用主线的新局自动存档")
		check(loop.state.has_evidence(&"mainline_goal"), "首次自动存档包含主线目标")
		loop.state.set_puzzle_solved(&"startup_preserve")
		check(loop.save_now(), "写入供继续流程使用的状态")
		print("MAINLINE_STARTUP_WRITE: %s (%d checks)" % ["PASS" if failures == 0 else "FAIL", checks])
		quit(0 if failures == 0 else 1)
		return
	check(loop.window._startup and paused, "主线启用时已有存档仍先等待选择")
	check(FileAccess.get_file_as_string(MAINLINE_SAVE) == before, "主线临时目标初始化不能覆盖旧档")
	await frames(30)
	check(FileAccess.get_file_as_string(MAINLINE_SAVE) == before, "等待选择期间始终保留旧档内容")
	if "--close-startup" in OS.get_cmdline_user_args():
		check(not loop.state.puzzle_flags.get("startup_preserve", false), "等待选择未提前应用存档")
		print("MAINLINE_STARTUP_CLOSE: %s (%d checks)" % ["PASS" if failures == 0 else "FAIL", checks])
		quit(0 if failures == 0 else 1)
		return
	await click(find_button(loop.window.content, "继续存档"))
	await frames(5)
	check(loop.state.puzzle_flags.get("startup_preserve", false) and not paused, "实际点击继续恢复原状态，正常操作")
	check(main.get_node("MainlineController").find_point(&"peek") != null, "继续后主线机关正确装回")
	print("MAINLINE_STARTUP_CONTINUE: %s (%d checks)" % ["PASS" if failures == 0 else "FAIL", checks])
	quit(0 if failures == 0 else 1)
