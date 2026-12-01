extends CanvasLayer

## 系统 9｜界面与反馈：显示提示与状态，将界面操作交给对应系统。
## 当前仅提供玩家系统验收所需的临时状态，不决定玩法规则。

const PlayerController = preload("res://Scripts/Player/Player.gd")

var _player: PlayerController

@onready var state_label: Label = $Panel/Margin/Content/State
@onready var speed_label: Label = $Panel/Margin/Content/Speeds


func bind_player(player: PlayerController) -> void:
	_player = player
	_player.movement_state_changed.connect(_on_movement_state_changed)
	_player.control_enabled_changed.connect(_on_control_enabled_changed)
	speed_label.text = "行走 %.0f px/s   /   奔跑 %.0f px/s" % [player.walk_speed, player.run_speed]
	_update_state()


func _on_movement_state_changed(_state: PlayerController.MovementState) -> void:
	_update_state()


func _on_control_enabled_changed(_enabled: bool) -> void:
	_update_state()


func _update_state() -> void:
	if not _player.control_enabled:
		state_label.text = "操作已锁定"
		state_label.modulate = Color(1.0, 0.8, 0.4)
		return
	var state_names: Array[String] = ["待机", "行走", "奔跑"]
	state_label.text = "状态：%s · 操作已启用" % state_names[_player.movement_state]
	state_label.modulate = Color(0.5, 0.95, 0.85)


func show_passage_prompt(text: String) -> void:
	$PassagePrompt.text = text
	$PassagePrompt.visible = not text.is_empty()


func show_room(room_name: String, floor_number: int) -> void:
	$Panel/Margin/Content/Title.text = "LOOP / %s · %d 楼" % [room_name, floor_number]


func show_notice(text: String) -> void:
	$Notice.text = text
	$Notice/Timer.start()


func clear_notice() -> void:
	$Notice/Timer.stop()
	$Notice.text = ""


func fade_to(alpha: float) -> void:
	var tween := create_tween()
	tween.tween_property($Transition/Fade, "color:a", alpha, 0.18)
	await tween.finished
