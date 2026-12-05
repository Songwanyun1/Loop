extends SceneTree

## 正式启动、自动存档、菜单和退出路径，使用专用隔离存档。
const TEST_PATH = "user://loop-startup-acceptance.json"
var main: Node
var loop: Node
var checks: int = 0
var failures: int = 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	root.size = Vector2i(1280, 720)
	var write := "--write" in OS.get_cmdline_user_args()
	if write:
		for suffix in ["", ".bak", ".tmp"]:
			if FileAccess.file_exists(TEST_PATH + suffix):
				DirAccess.remove_absolute(TEST_PATH + suffix)
	var before := FileAccess.get_file_as_string(TEST_PATH) if FileAccess.file_exists(TEST_PATH) else ""
	main = load("res://Scenes/Main.tscn").instantiate()
	main.monster_enabled = false
	main.mechanisms_enabled = false
	main.save_path = TEST_PATH
	root.add_child(main)
	loop = main.get_node("LoopController")
	await frames(8)
	if write:
		check(loop.window._startup and paused and not FileAccess.file_exists(TEST_PATH), "无存档也先显示标题菜单，不提前写入进度")
		await click(find_button(loop.window.content, "开始新游戏"))
		await click(find_button(loop.window.content, "确认开始新游戏"))
		check(FileAccess.file_exists(TEST_PATH) and not paused, "确认新游戏后完整保存并开始")
		loop.state.set_puzzle_solved(&"startup_saved_flag")
		loop.state.total_seconds = 240
		loop.state.loop_seconds = 120
		loop.world.restore_location(&"room_405", Vector2(720, 520))
		check(loop.save_now(), "正式运行写出405房间进度")
		loop.window.open_menu()
		check(loop.window.mode == "menu" and paused, "正式菜单可暂停")
		print("STARTUP_WRITE: %s (%d checks)" % ["PASS" if failures == 0 else "FAIL", checks])
		loop.window.save_and_quit()
		return
	check(loop.window.mode == "menu" and paused and loop.window._startup, "新进程检测已有存档，显示继续/新游戏选择")
	check(FileAccess.get_file_as_string(TEST_PATH) == before, "启动选择期间不覆盖已有存档")
	var time: float = loop.state.total_seconds
	await frames(12)
	check(loop.state.total_seconds == time, "启动菜单期间时钟不推进")
	if "--close-startup" in OS.get_cmdline_user_args():
		print("STARTUP_CLOSE: %s (%d checks)" % ["PASS" if failures == 0 else "FAIL", checks])
		loop.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
		return
	await capture("startup")
	await click(find_button(loop.window.content, "继续存档"))
	check(loop.window.mode.is_empty() and not paused and loop.world.current_room.room_id == &"room_405", "真实鼠标继续存档恢复405位置")
	check(loop.state.puzzle_flags.get("startup_saved_flag", false) and loop.state.total_seconds >= 240 and loop.state.total_seconds < 241, "继续保留谜题进度与累计时间，不计离线间隔")
	loop.clock.set_physics_process(false)
	check(loop.world.current_room.to_local(loop.player.global_position) == Vector2(720, 520), "继续恢复准确保存位置")
	loop.window.open_menu()
	await click(find_button(loop.window.content, "开始新游戏"))
	check(loop.state.puzzle_flags.get("startup_saved_flag", false), "进入新游戏确认界面尚不清除进度")
	await click(find_button(loop.window.content, "确认开始新游戏"))
	check(loop.world.current_room.room_id == &"room_403" and loop.state.loop_number == 1 and loop.state.puzzle_flags.is_empty(), "明确确认后重建403新局")
	check(not FileAccess.file_exists(TEST_PATH + ".bak"), "新局移除上一局备份，防止旧进度意外复活")
	check(not loop.saves.read_file(TEST_PATH).is_empty(), "新局完整状态已保存")
	print("STARTUP_READ: %s (%d checks)" % ["PASS" if failures == 0 else "FAIL", checks])
	quit(0 if failures == 0 else 1)

func find_button(parent: Node, text: String) -> Button:
	for child in parent.get_children():
		if child is Button and text == child.text:
			return child
		var found := find_button(child, text)
		if found != null: return found
	return null

func click(button: Button) -> void:
	check(button != null, "界面按钮存在")
	if button == null:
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

func frames(count: int) -> void:
	for index in range(count):
		await physics_frame
		await process_frame

func capture(label: String) -> void:
	if "--capture-loop-test" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png("res://.godot/loop-" + label + ".png") == OK, "渲染继续存档界面")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: ", label)
	else:
		failures += 1
		push_error("FAIL: " + label)
