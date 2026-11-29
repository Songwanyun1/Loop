class_name HotelRoom
extends Node2D
## 房间内容容器。进入房间、返回走廊和镜头切换将在转场系统中接入。

@export var room_id: StringName
@export var display_name: String = "房间"
@export var floor_number: int = 4
@export var room_size: Vector2 = Vector2(960, 720)


func get_camera_bounds() -> Rect2:
	return Rect2(global_position, room_size)
