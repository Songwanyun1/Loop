extends Node2D

## 启动入口（不计入九系统）：装配当前需要的节点、传递依赖并连接信号。
## 当前装配玩家、独立房间通行控制器和临时 HUD。

const PlayerController = preload("res://Scripts/Player/Player.gd")

@onready var player: PlayerController = $Player


func _ready() -> void:
	$HUD.bind_player(player)
	$WorldController.configure($Hotel, player, $HUD)
