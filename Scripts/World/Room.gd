@tool
class_name HotelRoom
extends Node2D

## 系统 2｜单个区域的数据、公共几何与节点入口；切换流程由 WorldController 编排。
@export var room_id: StringName
@export var display_name: String = "未命名区域"
@export var floor_number: int = 4
@export var room_size: Vector2 = Vector2(1920, 720)
@export var floor_y: float = 520.0
@export var background_color: Color = Color(0.09, 0.13, 0.18)


func _ready() -> void:
	var floor_shape := RectangleShape2D.new()
	floor_shape.size = Vector2(room_size.x + 64.0, 160.0)
	$Geometry/Floor/CollisionShape2D.shape = floor_shape
	$Geometry/Floor.position = Vector2(room_size.x / 2.0, floor_y + 80.0)
	var wall_shape := RectangleShape2D.new()
	wall_shape.size = Vector2(32.0, room_size.y + 320.0)
	$Geometry/LeftWall/CollisionShape2D.shape = wall_shape
	$Geometry/RightWall/CollisionShape2D.shape = wall_shape
	$Geometry/LeftWall.position = Vector2(-16.0, room_size.y / 2.0)
	$Geometry/RightWall.position = Vector2(room_size.x + 16.0, room_size.y / 2.0)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, room_size), background_color)
	for x in range(0, int(room_size.x), 160):
		draw_line(Vector2(x, 0), Vector2(x, floor_y), Color(0.16, 0.21, 0.27))
	draw_rect(Rect2(0, floor_y, room_size.x, room_size.y - floor_y), Color(0.15, 0.20, 0.25))
	draw_line(Vector2(0, floor_y), Vector2(room_size.x, floor_y), Color(0.4, 0.65, 0.68), 3.0)


func get_spawn_point(spawn_id: StringName) -> Marker2D:
	# 只接受直接子节点名称，不把外部 ID 当作任意 NodePath。
	for point in $SpawnPoints.get_children():
		if point is Marker2D and point.name == spawn_id:
			return point
	return null


func get_camera_bounds() -> Rect2:
	return Rect2(global_position, room_size)


func get_passages() -> Array[HotelPassage]:
	var result: Array[HotelPassage] = []
	for child in $Passages.get_children():
		if child is HotelPassage:
			result.append(child)
	return result


func apply_world_state(game_state: Node) -> void:
	for passage in get_passages():
		passage.apply_world_state(game_state)


func validate_spawn(spawn_id: StringName) -> bool:
	var point := get_spawn_point(spawn_id)
	if point == null:
		return false
	var local_point := to_local(point.global_position)
	return local_point.x >= 14.0 and local_point.x <= room_size.x - 14.0 and local_point.y >= 56.0 and local_point.y <= floor_y
