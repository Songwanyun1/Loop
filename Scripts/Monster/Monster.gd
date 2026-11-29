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
	direction = -1.0
	distraction_left = 0.0
	protect_entry()
	visible = not GameState.get_flag(&"power_off")
	update_status()

func _physics_process(delta: float) -> void:
	if not is_instance_valid(game) or game.busy or game.won or GameState.get_flag(&"power_off"):
		return
	attack_grace = maxf(0.0, attack_grace - delta)
	# 保护期内怪物不接近、不蓄力，留给玩家看清场景的时间。
	if attack_grace > 0.0:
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
	elif game.zone == &"floor4" and (detected or pursuing):
		current_state = State.CHASE
		if not warning_sent:
			warning_sent = true
			alert_left = alert_duration
			game.notify("它注意到你了，会先停顿一下。走开就能拉开距离；F9 可切换不死亡验证模式。")
		if alert_left > 0.0:
			alert_left = maxf(0.0, alert_left - delta)
		elif distance < 38.0:
			current_state = State.ATTACK
			if damage_enabled:
				attack_elapsed += delta
				if attack_elapsed >= attack_duration:
					attack_elapsed = 0.0
					game.get_node("LoopController").die("被走廊的高个子抓住", "警觉和抓取时它会停下；离开它就能避开。F9 可关闭怪物死亡判定进行验证。")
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
