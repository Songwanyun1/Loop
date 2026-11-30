extends Node2D

## 系统 1 验收辅助：绘制距离参照，提供输入锁定测试入口。
## 地面和边墙仅供玩家测试，不承担房间、通行或交互系统职责。

signal input_lock_toggle_requested


func _draw() -> void:
	draw_rect(Rect2(-960, -400, 3200, 920), Color(0.07, 0.10, 0.15))
	for x in range(-960, 2241, 160):
		draw_line(Vector2(x, -400), Vector2(x, 520), Color(0.10, 0.14, 0.20), 1.0)
	draw_line(Vector2(-960, 360), Vector2(2240, 360), Color(0.10, 0.14, 0.20), 1.0)
	draw_rect(Rect2(-992, 520, 3264, 160), Color(0.12, 0.17, 0.23))
	draw_line(Vector2(-960, 520), Vector2(2240, 520), Color(0.3, 0.55, 0.62), 3.0)
	for x in range(-960, 2241, 160):
		draw_line(Vector2(x, 520), Vector2(x, 536), Color(0.4, 0.62, 0.67), 2.0)
	draw_rect(Rect2(-992, -400, 32, 920), Color(0.3, 0.4, 0.5))
	draw_rect(Rect2(2240, -400, 32, 920), Color(0.3, 0.4, 0.5))


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_toggle_player_control") and not event.is_echo():
		input_lock_toggle_requested.emit()
		get_viewport().set_input_as_handled()
