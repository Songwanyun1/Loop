extends SceneTree
## 验证怪物给玩家的反应时间，以及可切换的无死亡测试模式。
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, label: String) -> void:
	print("PASS: " if condition else "FAIL: ", label)
	if not condition:
		failures.append(label)

func press_key(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	event = InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = false
	Input.parse_input_event(event)

func run() -> void:
	var game: Node = load("res://Scenes/Main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await process_frame
	var monster: Node = game.get_node("Monster")
	var player: Node = game.get_node("Player")
	var state: Node = root.get_node("GameState")
	monster.set_physics_process(false)
	player.set_physics_process(false)
	game.world.zone = &"floor4"
	player.global_position = Vector2(800, 510)
	monster.global_position = Vector2(800, 480)
	monster.protect_entry()
	monster._physics_process(3.5)
	check(not game.busy and monster.attack_elapsed == 0.0 and monster.global_position.x == 800.0, "出门保护期间贴身不会死亡，怪物也不会追近")
	monster.attack_grace = 0.0
	monster._physics_process(0.1)
	check(monster.alert_left > 0.0 and monster.attack_elapsed == 0.0 and not game.busy, "发现玩家先停顿警觉，不立即杀死")
	monster._physics_process(1.2)
	monster._physics_process(0.4)
	check(not game.busy and monster.attack_elapsed > 0.0, "贴身抓取还需蓄力，留有反应时间")
	player.global_position.x += 100.0
	monster._physics_process(0.1)
	check(monster.attack_elapsed == 0.0 and not game.busy, "走出抓取范围立即取消蓄力")
	check(monster.chase_speed < player.walk_speed, "怪物追逐速度低于玩家步行速度")
	monster.reset_monster()
	monster.attack_grace = 0.0
	player.global_position.x = 1200.0
	monster._physics_process(0.1)
	check(monster.current_state == monster.State.PATROL, "超出感知范围不会直接追玩家")
	monster.reset_monster()
	monster.attack_grace = 0.0
	player.global_position.x = 950.0
	monster.direction = -1.0
	monster._physics_process(0.1)
	check(monster.current_state == monster.State.PATROL, "玩家在远处背后时不会被全向锁定")
	await press_key(KEY_F9)
	check(not monster.damage_enabled and game.get_node("HUD/TestStatus").text.contains("已开启"), "F9 开启不死亡验证模式并持续显示状态")
	monster.attack_grace = 0.0
	monster.distraction_left = 0.0
	monster.alert_left = 0.0
	monster.warning_sent = true
	player.global_position.x = monster.global_position.x
	for tick in range(100):
		monster._physics_process(0.1)
	check(not game.busy and state.loop_count == 1, "不死亡模式持续贴身十秒也不会触发重生")
	await press_key(KEY_F10)
	await create_timer(0.8).timeout
	check(state.loop_count == 2 and game.world.zone == &"room403" and game.get_node("CorpseContainer").get_child_count() == 1, "不死亡模式下仍可按 F10 测试死亡尸体并回到 403")
	await press_key(KEY_F9)
	check(monster.damage_enabled and monster.attack_grace > 0.0, "F9 恢复威胁并重新提供保护时间")
	game.world.zone = &"floor4"
	player.global_position = Vector2(800, 510)
	monster.global_position = Vector2(800, 480)
	monster.attack_grace = 0.0
	monster._physics_process(0.1)
	monster._physics_process(1.2)
	monster._physics_process(1.0)
	await create_timer(0.8).timeout
	check(state.loop_count == 3 and game.world.zone == &"room403", "恢复威胁后完整警觉与抓取流程仍能触发死亡循环")
	print("MONSTER PACING RESULT: ", "PASS" if failures.is_empty() else "FAIL")
	quit(0 if failures.is_empty() else 1)
