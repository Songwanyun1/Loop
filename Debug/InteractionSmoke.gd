extends SceneTree

## 系统 3 集成验收：真实范围、键鼠输入、阅读锁定、证据与换房。
var _failures: int = 0
var _checks: int = 0
var _main: Node
var _interaction: Node
var _world: Node
var _player: CharacterBody2D
var _hud: CanvasLayer
var _state: Node
var _evidence_events: int = 0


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
	_interaction = _main.get_node("InteractionController")
	_world = _main.get_node("WorldController")
	_player = _main.get_node("Player")
	_hud = _main.get_node("HUD")
	_state = root.get_node("GameState")
	_state.evidence_discovered.connect(func(_id): _evidence_events += 1)
	await _frames(8)
	_isolate_interaction_fixture()
	await _near(Vector2(400, 520))
	var desk: HotelInteractable = _world.current_room.get_node("Contents/DeskNote")
	var notice: HotelInteractable = _world.current_room.get_node("Contents/DoorNotice")
	var door: HotelPassage = _world.current_room.get_node("Passages/ToCorridor")
	_check(_interaction.current_target == null and not _hud.get_node("PassagePrompt").visible, "远处没有目标和提示")
	_check(not _interaction.try_interact(desk) and not _interaction.reading, "直接请求不能远程阅读")
	await _tap(KEY_R)
	await _tap(KEY_E)
	_check(not _interaction.reading and not _world.transitioning, "无目标时 E/R 安全无效果")
	await _near(desk.global_position)
	_check(_interaction.current_target == desk and desk.selected, "靠近书桌自动选中并标记")
	_check("书桌便笺" in _hud.get_node("PassagePrompt").text, "提示标明当前对象名称")
	await _tap(KEY_R)
	_check(_interaction.current_target == desk, "只有一个目标时 R 保持目标")
	await _tap(KEY_E, true)
	_check(not _interaction.reading, "忽略 E 长按重复事件")
	await _tap(KEY_E)
	_check(_interaction.reading and _hud.get_node("ReadingWindow").visible, "E 打开阅读窗口")
	_check(not _player.control_enabled and _interaction.current_target == null, "阅读锁定玩家并清空世界目标")
	_check(_state.has_evidence(&"test_403_desk_note") and _evidence_events == 1, "阅读首次报告证据发现")
	_check("书桌上的便笺" in _hud.get_node("ReadingWindow/Center/Panel/Margin/Content/Title").text, "窗口显示对应标题")
	var start_position := _player.position
	Input.action_press("move_right")
	Input.action_press("run")
	await _frames(15)
	Input.action_release("move_right")
	Input.action_release("run")
	_check(_player.position.distance_to(start_position) < 0.1, "阅读期间移动和奔跑无效")
	await _tap(KEY_E)
	await _tap(KEY_R)
	_check(_interaction.reading and not _world.transitioning, "阅读期间 E/R 不穿透且不会关闭窗口")
	await _capture("desk-reading")
	await _tap(KEY_ESCAPE, true)
	_check(_interaction.reading, "Esc 重复事件不关闭阅读")
	await _tap(KEY_ESCAPE)
	_check(not _interaction.reading and _player.control_enabled, "Esc 关闭并恢复操作")
	_check(_interaction.current_target == desk, "关闭后重新显示范围内目标")
	await _tap(KEY_E)
	_check(_evidence_events == 1 and _state.get_discovered_evidence().size() == 1, "重复阅读不重复登记证据")
	var button: Button = _hud.get_node("ReadingWindow/Center/Panel/Margin/Content/Close")
	var click_position := button.get_global_rect().get_center()
	_mouse(click_position, true)
	await _frames(2)
	_mouse(click_position, false)
	await _frames(3)
	_check(not _interaction.reading and _player.control_enabled, "鼠标点击关闭按钮恢复操作")
	await _near(Vector2(300, 520))
	_check(_interaction.current_target == null and not desk.selected, "离开范围清除目标和标记")
	await _near(door.global_position)
	_check(_interaction.candidates.size() == 2 and _interaction.current_target == door, "重叠范围默认选中最近的门")
	_check("R 切换" in _hud.get_node("PassagePrompt").text, "多个目标时显示切换提示")
	await _tap(KEY_R)
	_check(_interaction.current_target == notice and notice.selected and not door.selected, "R 切换到告示且只有一个选中标记")
	await _frames(5)
	_check(_interaction.current_target == notice, "后续刷新保留手动选择")
	await _capture("overlap-target")
	await _tap(KEY_E)
	_check(_interaction.reading and _world.current_room.room_id == &"room_403", "选中告示时 E 只阅读不会通行")
	await _tap(KEY_F7)
	await _tap(KEY_E)
	await _tap(KEY_R)
	_check(door.can_travel() and not _world.transitioning, "门旁阅读阻止 F7/E/R 操作世界")
	_check(not _world.request_travel(door), "阅读期间直接通行请求也被拒绝")
	_mouse(Vector2(20, 650), true)
	_mouse(Vector2(20, 650), false)
	await _frames(3)
	_check(_interaction.reading, "点击遮罩不会关闭或操作世界")
	await _tap(KEY_ESCAPE)
	# 默认恢复最近的门，再验证循环切换与长按保护。
	_check(_interaction.current_target == door, "关闭后安全恢复附近目标")
	await _tap(KEY_R, true)
	_check(_interaction.current_target == door, "R 长按重复事件不切换")
	await _tap(KEY_R)
	await _tap(KEY_R)
	_check(_interaction.current_target == door, "R 可以循环返回门")
	await _tap(KEY_F7)
	await _tap(KEY_E)
	_check(not _world.transitioning and "锁定" in _hud.get_node("PassagePrompt").text, "统一交互保留门锁检查及原因")
	await _tap(KEY_F7)
	await _tap(KEY_E)
	_check(_world.transitioning and _interaction.current_target == null, "转场立即清除交互目标")
	await _finish_transition()
	_check(_world.current_room.room_id == &"corridor_4" and _player.control_enabled, "门仍可正常切换走廊")
	_check(not _hud.get_node("ReadingWindow").visible and _state.get_discovered_evidence().size() == 2, "换房保留两条证据且阅读窗口关闭")
	await _tap(KEY_E)
	await _finish_transition()
	_check(_world.current_room.room_id == &"room_403", "统一交互支持返回 403")
	_isolate_interaction_fixture()
	await _near(_world.current_room.get_node("Contents/DeskNote").global_position)
	await _tap(KEY_E)
	_check(_interaction.reading and _evidence_events == 2, "重载房间后可阅读且证据不重复")
	await _tap(KEY_ESCAPE)
	_player.set_control_enabled(false)
	await _tap(KEY_E)
	_check(not _interaction.reading and not _player.control_enabled, "已有操作锁定时不启动阅读或解除锁定")
	_player.set_control_enabled(true)
	await _frames(3)
	var freed_desk: Node = _world.current_room.get_node("Contents/DeskNote")
	freed_desk.queue_free()
	await _frames(4)
	_check(_interaction.current_target == null, "目标删除后安全清空引用")
	_check(not _state.discover_evidence(&"") and _state.get_discovered_evidence().size() == 2, "空证据 ID 不创建记录")
	print("INTERACTION_SMOKE: %s (%d checks)" % ["PASS" if _failures == 0 else "FAIL", _checks])
	quit(0 if _failures == 0 else 1)


func _near(position: Vector2) -> void:
	_player.place_in_room(position, _world.current_room.get_camera_bounds())
	await _frames(5)


func _tap(key: Key, echo: bool = false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = true
	event.echo = echo
	Input.parse_input_event(event)
	await _frames(2)
	event = InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = false
	Input.parse_input_event(event)
	await _frames(2)


func _mouse(position: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = position
	event.global_position = position
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	Input.parse_input_event(event)


func _finish_transition() -> void:
	for frame in range(180):
		if not _world.transitioning:
			await _frames(5)
			return
		await _frames(1)
	_check(false, "转场按时完成")


func _frames(count: int) -> void:
	for frame in range(count):
		await physics_frame
		await process_frame


func _capture(label: String) -> void:
	if "--capture-interaction-test" not in OS.get_cmdline_user_args():
		return
	await RenderingServer.frame_post_draw
	var path := OS.get_environment("TEMP").path_join("loop-interaction-%s.png" % label)
	_check(root.get_texture().get_image().save_png(path) == OK, "保存截图 " + label)
	print("SCREENSHOT: ", path)


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("PASS: ", description)
	else:
		_failures += 1
		push_error("FAIL: " + description)

func _isolate_interaction_fixture() -> void:
	var room: Node = _world.current_room
	for child in room.get_node("Contents").get_children():
		if child is HotelInteractable and child.name not in [&"DeskNote", &"DoorNotice"]:
			child.free()
	room.get_node("Contents/DoorNotice").position = room.get_node("Passages/ToCorridor").position + Vector2(40, 0)
	_interaction.refresh_targets()
