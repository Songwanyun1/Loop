extends Node2D

## 启动入口（不计入九系统）：装配当前需要的节点、传递依赖并连接信号。
## 当前只装配玩家、验收测试区和临时 HUD。

const PlayerController = preload("res://Scripts/Player/Player.gd")

@onready var player: PlayerController = $Player


func _ready() -> void:
	$HUD/Panel.show()
	$HUD.bind_player(player)
	$HUD/Panel/Margin/Content/Title.text = "LOOP / 玩家独立回归测试"
	$HUD/Panel/Margin/Content/Controls.text = "A/D 或方向键移动 · Shift 奔跑\nF6 锁定 / 解锁操作"
	$Hotel/PlayerTestArea.input_lock_toggle_requested.connect(_toggle_test_input_lock)


func _toggle_test_input_lock() -> void:
	player.set_control_enabled(not player.control_enabled)
