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
	_main.monster_enabled = false
	_main.persistence_enabled = false
	_main.mechanisms_enabled = false
	root.add_child(_main)
	_main.get_node("DebugControls").enabled = true
	_world = _main.get_node("WorldController")
	_player = _main.get_node("Player")
	_hud = _main.get_node("HUD")
	_state = root.get_node("GameState")
	await _frames(8)
	var room: HotelRoom = _world.current_room
	_check(room.room_id == &"room_403", "初始区域为四楼403")
	_check(_player.is_on_floor() and _player.position == room.get_node("SpawnPoints/Default").position, "实际场景出生点与地面正确")
	_check(_main.get_node("Hotel").get_child_count() == 1, "只加载一个独立房间")
	_player.place_in_room(Vector2(400, room.floor_y), room.get_camera_bounds())
	await _frames(5)
	var door: HotelPassage = room.get_node("Passages/ToCorridor")
	_check(not _world.request_travel(door), "直接请求不能绕过门的距离限制")
	Input.action_press("move_right")
	await _frames(60)
	_check(absf(_player.position.x - 580.0) < 4, "接入房间后行走速度保持180")
	Input.action_press("run")
	await _frames(400)
	_check(absf(_player.position.x - (room.room_size.x - 14)) < 1, "房间右墙阻挡")
	_check(absf(_player.camera.get_screen_center_position().x - (room.room_size.x - 640)) < 1, "右侧镜头限制生效")
	Input.action_release("move_right")
	Input.action_press("move_left")
	await _frames(400)
	_check(absf(_player.position.x - 14) < 1, "房间左墙阻挡")
	_check(absf(_player.camera.get_screen_center_position().x - 640) < 1, "左侧镜头限制生效")
	Input.action_release("move_left")
	Input.action_release("run")
	await _near("ToCorridor")
	_check("按 E" in _hud.get_node("PassagePrompt").text, "靠近实际入口显示交互提示")
	_key(KEY_F7, true)
	_key(KEY_F7, false)
	await _frames(3)
	_check(not door.can_travel(), "测试夹具明确开启后F7可切换门锁")
	_key(KEY_F7, true, true)
	await _frames(2)
	_check(not door.can_travel(), "F7重复事件不切换状态")
	await _press_e()
	_check(_world.current_room == room and _player.control_enabled, "锁门阻止切换且不锁死玩家")
	_key(KEY_F7, true)
	_key(KEY_F7, false)
	await _frames(3)
	_key(KEY_E, true)
	await _frames(3)
	_key(KEY_E, false)
	_check(_world.transitioning and not _player.control_enabled, "转场期间锁定玩家")
	_check(not _world.request_travel(door), "转场拒绝并发请求")
	await _finish_transition()
	_check(_world.current_room.room_id == &"corridor_4", "门连接四楼走廊")
	_check(_player.position == _world.current_room.get_node("SpawnPoints/From403").position, "切换使用目标场景实际出生点")
	_check(_player.velocity == Vector2.ZERO and _player.control_enabled, "转场结束清零速度并恢复操作")
	_check(is_zero_approx(_hud.get_node("Transition/Fade").color.a), "淡入完成遮罩透明")
	_check(_main.get_node("Player") == _player and _main.get_node("HUD") == _hud, "玩家和HUD跨区域保留")
	_state.set_passage_state(&"door_403", 1)
	_check(not _world.current_room.get_node("Passages/To403").can_travel(), "门两侧共享锁定状态")
	_state.set_passage_state(&"door_403", 0)
	await _near("To403")
	var original: Node = _world.current_room
	door = original.get_node("Passages/To403")
	door.target_room_id = &"missing_room"
	await _press_e()
	_check(_world.current_room == original and "不存在" in _hud.get_node("Notice").text, "无效目标保留原场景并显示原因")
	door.target_room_id = &"room_403"
	var valid_spawn: StringName = door.target_spawn_id
	door.target_spawn_id = &"MissingSpawn"
	await _press_e()
	_check(_world.current_room == original and "出生点" in _hud.get_node("Notice").text, "无效出生点安全失败")
	_check(_player.control_enabled and is_zero_approx(_hud.get_node("Transition/Fade").color.a), "失败后无黑屏和输入锁")
	door.target_spawn_id = valid_spawn
	await _press_e()
	_check(_world.current_room.room_id == &"room_403", "修复配置后仍可回到403")
	_check(_player.position == _world.current_room.get_node("SpawnPoints/FromCorridor").position, "返回使用入口出生点")
	await _near("ToCorridor")
	await _press_e()
	await _near("Downstairs")
	await _press_e()
	_check(_world.current_room.room_id == &"corridor_3", "走廊下楼直接抵达三楼")
	_check(_player.position == _world.current_room.get_node("SpawnPoints/FromUpstairs").position, "抵达三楼上行楼梯旁")
	await _near("Upstairs")
	await _press_e()
	_check(_world.current_room.room_id == &"corridor_4", "三楼走廊直接上楼返回四楼")
	_check(_main.get_node("Hotel").get_child_count() == 1, "往返后仅保留一个区域")
	_check(not _state.set_passage_state(&"unknown", 1) and not _state.set_passage_state(&"door_403", 7), "拒绝未知入口和非法状态")
	print("WORLD_SMOKE: ", "PASS" if _failures == 0 else "FAIL (%d)" % _failures)
	quit(0 if _failures == 0 else 1)

func _near(passage_name: String) -> void:
	var passage: HotelPassage = _world.current_room.get_node("Passages/" + passage_name)
	_player.place_in_room(passage.global_position, _world.current_room.get_camera_bounds())
	await _frames(5)
	_main.get_node("InteractionController")._select(passage)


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
