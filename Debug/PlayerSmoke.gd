extends SceneTree

## 系统 1 回归检查：通过真实场景和输入验证移动、碰撞、镜头与锁定。
## 运行：Godot --headless --path . --fixed-fps 60 --script res://Debug/PlayerSmoke.gd
## 非 headless 时追加 -- --capture-player-test，可保存临时截图供布局检查。

const PlayerController = preload("res://Scripts/Player/Player.gd")

var _failures: int = 0
var _main: Node2D
var _player: PlayerController


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	_main = load("res://Debug/PlayerTestMain.tscn").instantiate()
	root.add_child(_main)
	_player = _main.get_node("Player")
	await _frames(10)
	_check(_player.is_on_floor(), "玩家落在测试地面")
	_check(absf(_player.position.y - 520.0) < 1.0, "脚底与地面接触")
	var camera_y: float = _player.camera.global_position.y
	_check(is_equal_approx(camera_y, 340.0), "镜头初始偏移正确")

	var start_x: float = _player.position.x
	Input.action_press("move_right")
	await _frames(60)
	var walked: float = _player.position.x - start_x
	_check(absf(walked - 180.0) < 4.0, "行走速度为 180 px/s")
	_check(_player.movement_state == PlayerController.MovementState.WALKING, "行走状态")
	_check("行走" in _main.get_node("HUD/Panel/Margin/Content/State").text, "HUD 显示行走")
	Input.action_press("run")
	start_x = _player.position.x
	await _frames(60)
	_check(absf((_player.position.x - start_x) - 300.0) < 6.0, "奔跑速度为 300 px/s")
	_check(_player.movement_state == PlayerController.MovementState.RUNNING, "奔跑状态")
	Input.action_release("run")
	await _frames(2)
	_check(is_equal_approx(_player.velocity.x, 180.0), "松开 Shift 恢复行走")
	Input.action_release("move_right")
	await _frames(2)
	start_x = _player.position.x
	await _frames(10)
	_check(is_equal_approx(_player.position.x, start_x), "松开方向键停止")
	_check(_player.movement_state == PlayerController.MovementState.IDLE, "停止后待机")
	_check(_player.facing_direction == 1, "待机保留朝向")

	Input.action_press("move_left")
	await _frames(10)
	_check(_player.facing_direction == -1 and _player.visual.scale.x < 0, "向左移动并翻转外观")
	Input.action_press("move_right")
	await _frames(2)
	_check(is_zero_approx(_player.velocity.x), "同时按左右时停止")
	Input.action_release("move_left")
	Input.action_release("move_right")

	# 锁定必须挡住仍然按住的移动和奔跑，同时保留重力与碰撞。
	Input.action_press("move_right")
	Input.action_press("run")
	_player.set_control_enabled(false)
	_player.position.y = 300.0
	start_x = _player.position.x
	await _frames(60)
	_check(is_equal_approx(_player.position.x, start_x), "锁定后按住方向和奔跑也不能移动")
	_check(_player.is_on_floor(), "锁定时仍正常落地")
	_check(is_equal_approx(_player.camera.global_position.y, camera_y), "镜头高度不随下落变化")
	_check("操作已锁定" in _main.get_node("HUD/Panel/Margin/Content/State").text, "HUD 显示锁定")
	_player.set_control_enabled(true)
	await _frames(2)
	_check(_player.velocity.x > 0, "解锁后恢复操作")
	Input.action_release("move_right")
	Input.action_release("run")

	# 使用物理按键事件覆盖 Input Map 和调试入口，而非只直接调用玩家方法。
	for key in [KEY_A, KEY_D, KEY_LEFT, KEY_RIGHT]:
		_send_key(key, true)
		await _frames(2)
		var expected_direction: int = -1 if key in [KEY_A, KEY_LEFT] else 1
		_check(_player.velocity.x * expected_direction > 0, "物理方向键 %s" % OS.get_keycode_string(key))
		_send_key(key, false)
		await _frames(2)
	_send_key(KEY_D, true)
	_send_key(KEY_SHIFT, true)
	await _frames(2)
	_check(is_equal_approx(_player.velocity.x, 300.0), "物理 Shift 键触发奔跑")
	_send_key(KEY_F6, true)
	await _frames(2)
	_check(not _player.control_enabled, "F6 锁定操作")
	_send_key(KEY_F6, true, true)
	await _frames(2)
	_check(not _player.control_enabled, "按键重复事件不反复切换锁定")
	_send_key(KEY_F6, false)
	_send_key(KEY_F6, true)
	await _frames(2)
	_check(_player.control_enabled, "再次 F6 解锁")
	_send_key(KEY_F6, false)
	_send_key(KEY_D, false)
	_send_key(KEY_SHIFT, false)
	await _frames(2)

	Input.action_press("move_right")
	Input.action_press("run")
	await _frames(480)
	_check(_player.position.x <= 2226.5 and _player.position.x > 2220.0, "右侧边墙阻挡玩家 (x=%.2f)" % _player.position.x)
	_check(_player.movement_state == PlayerController.MovementState.IDLE, "顶住墙时显示待机")
	Input.action_release("move_right")
	Input.action_press("move_left")
	await _frames(720)
	_check(_player.position.x >= -946.5 and _player.position.x < -940.0, "左侧边墙阻挡玩家")
	_check(is_equal_approx(_player.camera.global_position.x, _player.global_position.x), "镜头横向跟随")
	_check(is_equal_approx(_player.camera.global_position.y, camera_y), "长距离移动后镜头高度固定")
	Input.action_release("move_left")
	Input.action_release("run")
	await _frames(2)

	if "--capture-player-test" in OS.get_cmdline_user_args():
		_player.position = Vector2(0, 520)
		await _frames(3)
		await RenderingServer.frame_post_draw
		var screenshot_path: String = OS.get_environment("TEMP").path_join("loop-player-test.png")
		var result: Error = root.get_texture().get_image().save_png(screenshot_path)
		_check(result == OK, "保存布局截图")
		print("SCREENSHOT: ", screenshot_path)

	print("PLAYER_SMOKE: ", "PASS" if _failures == 0 else "FAIL (%d)" % _failures)
	quit(0 if _failures == 0 else 1)


func _frames(count: int) -> void:
	for frame in range(count):
		await physics_frame
		await process_frame


func _send_key(key: Key, pressed: bool, echo: bool = false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = pressed
	event.echo = echo
	Input.parse_input_event(event)


func _check(condition: bool, description: String) -> void:
	if condition:
		print("PASS: ", description)
	else:
		_failures += 1
		push_error("FAIL: " + description)
