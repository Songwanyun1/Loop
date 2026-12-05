extends "res://Debug/PresentationSmoke.gd"

func run() -> void:
	root.size = Vector2i(1280, 720)
	var normal_path := "user://savegame.json"
	var existed := FileAccess.file_exists(normal_path)
	var before := FileAccess.get_sha256(normal_path) if existed else ""
	main = load("res://Scenes/Main.tscn").instantiate()
	root.add_child(main)
	await frames(8)
	var loop: Node = main.get_node("LoopController")
	check(main.room_preview and loop.preview_mode and not main.persistence_enabled, "布局工具入口使用隔离试玩模式")
	check(loop.world.current_room.room_id == &"room_405", "命令行实际进入所选房间")
	check(not main.has_node("MonsterController") and not paused, "房间试玩关闭怪物并直接可操作")
	check(loop.saves.path != normal_path and not loop.autosave_enabled, "试玩使用独立路径且不自动写盘")
	loop.window.open_menu()
	check(not loop.window.view.get_node("%Save").visible and not loop.window.view.get_node("%Continue").visible, "试玩菜单不提供正式存读档入口")
	loop.window.close_window()
	loop.saves.path = "user://room-preview-system9-test.json"
	check(loop.save_now() and loop.load_game(), "显式存读档也只使用独立夹具路径")
	check(FileAccess.file_exists(normal_path) == existed and (not existed or FileAccess.get_sha256(normal_path) == before), "房间试玩全过程没有修改正式存档")
	print("ROOM_PREVIEW_SMOKE: %s (%d checks)" % ["PASS" if failures == 0 else "FAIL", checks])
	quit(0 if failures == 0 else 1)
