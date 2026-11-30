extends CharacterBody2D
## 发现、追逐和抓取都有反应窗口，便于灰盒验证。

enum State { PATROL, INVESTIGATE, CHASE, ATTACK, CHARGE, IMPALED, RETREAT }
@export var move_speed: float = 60.0
@export var chase_speed: float = 140.0
@export var detection_distance: float = 190.0
@export var alert_duration: float = 1.2
@export var attack_duration: float = 0.9
@export var entry_protection: float = 4.0
@export var damage_enabled: bool = true
var current_state: State = State.PATROL
var game: Node
var direction: float = -1.0
var distraction_left: float = 0.0
var distraction_x: float = 80.0
var attack_grace: float = 0.0
var warning_sent: bool = false
var alert_left: float = 0.0
var attack_elapsed: float = 0.0
var current_zone: StringName = &"floor4"
var charge_pending: bool = false
var lure_delay: float = 0.0
@export var charge_speed: float = 340.0
@export var charge_warning: float = 2.0

func lure_to_trap() -> void:
	# 单段楼梯转场：从三楼右侧出现，先预警，再沿固定方向冲锋。
	current_zone = &"floor3"
	global_position = Vector2(1150, 1480)
	direction = -1.0
	clear_pursuit()
	charge_pending = true
	lure_delay = charge_warning
	distraction_left = 0.0
	attack_grace = 0.0
	show()

func protect_entry() -> void:
	attack_grace = entry_protection
	clear_pursuit()

func clear_pursuit() -> void:
	warning_sent = false
	alert_left = 0.0
	attack_elapsed = 0.0
	current_state = State.PATROL

func update_status() -> void:
	var status: Label = $Status
	if not damage_enabled:
		status.text = "验证模式 · 不造成死亡"
	elif attack_grace > 0.0:
		status.text = "出门保护 %.1f 秒" % attack_grace
	elif charge_pending:
		status.text = "即将向左冲锋！" if lure_delay > 0.0 else "冲锋 · 无法转向"
	elif current_state == State.ATTACK:
		status.text = "抓取蓄力 · 离开它！"
	elif alert_left > 0.0:
		status.text = "警觉 · 即将追逐"
	elif current_state == State.CHASE:
		status.text = "正在追逐"
	elif current_state == State.INVESTIGATE:
		status.text = "调查声源"
	else:
		status.text = "巡逻"
	$Placeholder.color = Color("#9e5c4a") if current_state == State.ATTACK else Color("#593333")

func reset_monster() -> void:
	global_position = Vector2(800, 480)
	current_zone = &"floor4"
	charge_pending = false
	direction = -1.0
	distraction_left = 0.0
	protect_entry()
	visible = true
	update_status()

func _physics_process(delta: float) -> void:
	if not is_instance_valid(game) or game.busy or game.mechanisms.won or game.hud.menu_open or game.mechanisms.safe_time > 0.0:
		return
	attack_grace = maxf(0.0, attack_grace - delta)
	# 保护同样约束冲锋；关闭面板或切回威胁模式后不能立即撞死。
	if attack_grace > 0.0:
		clear_pursuit()
		update_status()
		return
	if charge_pending:
		if lure_delay > 0.0:
			lure_delay = maxf(0.0, lure_delay - delta)
		else:
			current_state = State.CHARGE
			var old_x: float = global_position.x
			global_position.x -= charge_speed * delta
			if game.mechanisms.check_spear_hit(old_x, global_position.x):
				return
			var player: Node = game.get_node("Player")
			if game.world.zone == current_zone and damage_enabled and player.global_position.x >= global_position.x - 30.0 and player.global_position.x <= old_x + 30.0:
				game.loop.die("没能挡住冲锋", "先把长矛装在底座上，再到左边开收音机。")
			if global_position.x < 180.0:
				charge_pending = false
				clear_pursuit()
		update_status()
		return
	var target: Node = game.get_node("Player")
	var offset_x: float = target.global_position.x - global_position.x
	var distance: float = absf(offset_x)
	var detected: bool = distance < detection_distance and (offset_x * direction >= 0.0 or distance < 60.0)
	var pursuing: bool = current_state in [State.CHASE, State.ATTACK] and distance < detection_distance + 80.0
	distraction_left = maxf(0.0, distraction_left - delta)
	if distraction_left > 0.0:
		clear_pursuit()
		current_state = State.INVESTIGATE
		direction = signf(distraction_x - global_position.x)
		global_position.x = move_toward(global_position.x, distraction_x, move_speed * 1.5 * delta)
	elif game.world.zone == current_zone and (detected or pursuing):
		current_state = State.CHASE
		if not warning_sent:
			warning_sent = true
			alert_left = alert_duration
			game.hud.notify("它注意到你了，会先停顿一下。走开就能拉开距离；F9 可切换不死亡验证模式。")
		if alert_left > 0.0:
			alert_left = maxf(0.0, alert_left - delta)
		elif distance < 38.0:
			current_state = State.ATTACK
			if damage_enabled:
				attack_elapsed += delta
				if attack_elapsed >= attack_duration:
					attack_elapsed = 0.0
					game.loop.die("被走廊的高个子抓住", "警觉和抓取时它会停下；离开它就能避开。F9 可关闭怪物死亡判定进行验证。")
			else:
				attack_elapsed = 0.0
		else:
			attack_elapsed = 0.0
			direction = signf(offset_x)
			global_position.x += direction * chase_speed * delta
	else:
		clear_pursuit()
		if global_position.x <= 370.0:
			direction = 1.0
		elif global_position.x >= 1070.0:
			direction = -1.0
		global_position.x += direction * move_speed * delta
	update_status()

func toggle_damage() -> void:
	damage_enabled = not damage_enabled
	protect_entry()
	update_status()
	game.hud.set_test_status("F9：开启不死亡验证模式 | F10：模拟死亡" if damage_enabled else "验证模式已开启：怪物不造成死亡 | F9 恢复 | F10 模拟死亡")
	game.hud.notify("怪物死亡判定已恢复，获得保护。" if damage_enabled else "不死亡模式已开启；陷阱和出口仍需正常完成，F10 可验证死亡。")
