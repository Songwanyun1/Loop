extends SceneTree

## 系统 2 集成验收：真实场景、物理范围和 E/F7 输入；失败路径须保留原房间及操作。
## Godot --headless --path . --fixed-fps 60 --script res://Debug/WorldSmoke.gd
## 渲染运行可追加 -- --capture-world-test 保存验收截图。
var _failures: int = 0
var _main: Node
var _world: Node
var _player: CharacterBody2D
var _hud: CanvasLayer
var _state: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	_main = load("res://Scenes/Main.tscn").instantiate()
	root.add_child(_main)
	_world = _main.get_node("WorldController")
	_player = _main.get_node("Player")
	_hud = _main.get_node("HUD")
	_state = root.get_node("GameState")
	await _frames(8)
	_check(_world.current_room.room_id == &"room_403", "初始区域为四楼 403")
	_check(_player.is_on_floor() and absf(_player.position.x - 300.0) < 0.1, "指定出生点与地面正确")
	_check(_main.get_node("Hotel").get_child_count() == 1, "只加载一个独立房间")
	_check(not _hud.get_node("PassagePrompt").visible, "远离入口不显示提示")
	_key(KEY_E, true)
	await _frames(3)
	_key(KEY_E, false)
	_check(not _world.transitioning, "远处按 E 不切换")
	var door: HotelPassage = _world.current_room.get_node("Passages/ToCorridor")
	_check(not _world.request_travel(door), "直接请求也不能绕过距离限制")
	await _capture("403")

	# 在真实房间复验移动及两侧墙壁，镜头必须停在区域边界。
	Input.action_press("move_right")
	await _frames(60)
	_check(absf(_player.position.x - 480.0) < 4.0, "接入房间后行走速度保持 180")
	Input.action_press("run")
	await _frames(400)
	_check(absf(_player.position.x - 1906.0) < 1.0, "房间右墙阻挡")
	_check(absf(_player.camera.get_screen_center_position().x - 1280.0) < 1.0, "右侧镜头限制生效")
	Input.action_release("move_right")
	Input.action_press("move_left")
	await _frames(400)
	_check(absf(_player.position.x - 14.0) < 1.0, "房间左墙阻挡")
	_check(absf(_player.camera.get_screen_center_position().x - 640.0) < 1.0, "左侧镜头限制生效")
	Input.action_release("move_left")
	Input.action_release("run")
	await _near("ToCorridor")
	_check("按 E" in _hud.get_node("PassagePrompt").text, "靠近门显示按 E 进入")
	_key(KEY_F7, true)
	_key(KEY_F7, false)
	await _frames(3)
	_check(not door.can_travel() and "锁定" in _hud.get_node("PassagePrompt").text, "F7 锁门并同步提示")
	_key(KEY_F7, true, true)
	await _frames(2)
	_check(not door.can_travel(), "F7 重复事件不切换状态")
	await _press_e()
	_check(_world.current_room.room_id == &"room_403" and _player.control_enabled, "锁门阻止切换且不锁死玩家")
	_key(KEY_F7, true)
	_key(KEY_F7, false)
	await _frames(2)
	_check(_hud.get_node("Notice").text.is_empty(), "解锁时清除旧阻挡提示")

	_key(KEY_E, true)
	await _frames(3)
	_check(_world.transitioning and not _player.control_enabled, "转场期间锁定玩家")
	_check(_hud.get_node("Transition/Fade").color.a > 0.0, "淡出遮罩生效")
	_check(not _world.request_travel(door), "转场期间拒绝重复请求")
	_key(KEY_E, true, true)
	await _finish_transition()
	_check(_world.current_room.room_id == &"corridor_4", "门连接四楼走廊")
	_check(absf(_player.position.x - 300.0) < 1.0 and _player.is_on_floor(), "进入走廊后位于 403 门口")
	_check(_player.velocity == Vector2.ZERO and _player.control_enabled, "转场完成速度清零并恢复操作")
	_check(is_zero_approx(_hud.get_node("Transition/Fade").color.a), "淡入完成遮罩透明")
	_check(_hud.get_node("Notice").text.is_empty(), "成功切换不携带旧错误提示")
	_check(_main.get_node("Player") == _player and _main.get_node("HUD") == _hud, "玩家和 HUD 实例跨区域保留")
	_key(KEY_E, true, true)
	await _frames(5)
	_check(not _world.transitioning, "按住 E 的重复事件不自动返回")
	_key(KEY_E, false)
	await _capture("corridor4-door")

	# 门两侧共用同一状态 ID；通过楼梯绕行后仍保留门锁。
	_state.set_passage_state(&"door_403", 1)
	await _near("Downstairs")
	_state.set_passage_state(&"stairs_4_3", 1)
	await _frames(2)
	_check("损毁" in _hud.get_node("PassagePrompt").text, "损毁楼梯显示阻挡原因")
	await _capture("stairs-damaged")
	await _press_e()
	_check(_world.current_room.room_id == &"corridor_4", "损毁楼梯不能下楼")
	_state.set_passage_state(&"stairs_4_3", 0)
	await _press_e()
	_check(_world.current_room.room_id == &"corridor_3" and _world.current_room.floor_number == 3, "完好楼梯可切换到三楼")
	_check(_player.position.distance_to(Vector2(1700, 560)) < 1.0, "不同楼层采用自己的出生点高度")
	_check(_player.camera.limit_right == 2240 and _player.camera.limit_bottom == 800, "切换后应用目标房间镜头范围")
	_check(_player.is_on_floor(), "不同高度房间落地正确")
	_check(_state.get_passage_state(&"door_403") == 1, "跨楼层保留门锁状态")
	_state.set_passage_state(&"stairs_4_3", 1)
	await _frames(2)
	_check(not _world.current_passage.can_travel(), "楼梯另一端共享损毁状态")
	_state.set_passage_state(&"stairs_4_3", 0)
	await _frames(2)
	_check("按 E 上楼" in _hud.get_node("PassagePrompt").text, "修复楼梯后提示恢复为可上楼")
	await _capture("corridor3")
	await _press_e()
	_check(_world.current_room.room_id == &"corridor_4", "楼梯可以返回四楼")
	await _near("To403")
	_check(not _world.current_passage.can_travel(), "重新加载走廊后门仍锁定")
	_state.set_passage_state(&"door_403", 0)
	await _press_e()
	_check(_world.current_room.room_id == &"room_403", "门可返回 403")
	_check(_world.current_passage != null and _world.current_passage.can_travel(), "门两侧共享解锁状态")
	_check(absf(_player.position.x - 1600.0) < 1.0, "返回时使用入口出生点而非默认出生点")

	# 错误目标不丢失原场景，不产生残留实例、黑屏或锁定。
	var original_room: Node = _world.current_room
	door = _world.current_passage
	door.target_room_id = &"missing_room"
	await _press_e()
	_check(_world.current_room == original_room and "不存在" in _hud.get_node("Notice").text, "目标区域缺失时保留原房间并提示")
	door.target_room_id = &"corridor_4"
	door.target_spawn_id = &"MissingSpawn"
	await _press_e()
	_check(_world.current_room == original_room and "出生点" in _hud.get_node("Notice").text, "目标出生点缺失时安全失败")
	door.target_spawn_id = &"From403"
	_check(_player.control_enabled and is_zero_approx(_hud.get_node("Transition/Fade").color.a), "失败后操作与遮罩正常")
	await _press_e()
	_check(_world.current_room.room_id == &"corridor_4", "修正入口配置后仍可正常切换")
	_check(_main.get_node("Hotel").get_child_count() == 1, "多次往返后只保留一个房间实例")
	_check(not _state.set_passage_state(&"unknown", 1) and not _state.set_passage_state(&"door_403", 7), "拒绝未知入口及非法状态写入")
	print("WORLD_SMOKE: ", "PASS" if _failures == 0 else "FAIL (%d)" % _failures)
	quit(0 if _failures == 0 else 1)


func _near(passage_name: String) -> void:
	var passage: HotelPassage = _world.current_room.get_node("Passages/" + passage_name)
	_player.place_in_room(passage.global_position, _world.current_room.get_camera_bounds())
	await _frames(5)


func _press_e() -> void:
	_key(KEY_E, true)
	await _frames(3)
	_key(KEY_E, false)
	await _finish_transition()


func _finish_transition() -> void:
	for frame in range(180):
		if not _world.transitioning:
			await _frames(4)
			return
		await _frames(1)
	_check(false, "转场在限定时间内完成")


func _frames(count: int) -> void:
	for frame in range(count):
		await physics_frame
		await process_frame


func _key(key: Key, pressed: bool, echo: bool = false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = pressed
	event.echo = echo
	Input.parse_input_event(event)


func _capture(label: String) -> void:
	if "--capture-world-test" not in OS.get_cmdline_user_args():
		return
	await RenderingServer.frame_post_draw
	var path: String = OS.get_environment("TEMP").path_join("loop-world-%s.png" % label)
	_check(root.get_texture().get_image().save_png(path) == OK, "保存截图 " + label)
	print("SCREENSHOT: ", path)


func _check(condition: bool, description: String) -> void:
	if condition:
		print("PASS: ", description)
	else:
		_failures += 1
		push_error("FAIL: " + description)
