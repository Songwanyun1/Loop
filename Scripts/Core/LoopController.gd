extends Node
## 死亡、尸体转移、怪物重置的统一入口，后续在这里串接。

signal loop_started(loop_number: int)

@export var player: CharacterBody2D
@export var respawn_point: Marker2D


func place_player_at_spawn() -> void:
	if not is_instance_valid(player) or not is_instance_valid(respawn_point):
		return
	player.velocity = Vector2.ZERO
	player.global_position = respawn_point.global_position
