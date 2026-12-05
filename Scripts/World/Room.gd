@tool
class_name HotelRoom
extends Node2D

## 系统 2｜单个区域的数据、公共几何与节点入口；切换流程由 WorldController 编排。
## 后续提供区域恢复接入点；物品、谜题、计时与怪物持续状态由所属系统维护。
## 通行状态在此恢复，物品监听 room_changed 自行恢复；不集中实现各系统业务。
@export var room_id: StringName
@export var display_name: String = "未命名区域"
@export var floor_number: int = 4
@export var room_size: Vector2 = Vector2(1920, 720):
	set(value): room_size = value; _refresh_geometry()
@export var floor_y: float = 520.0:
	set(value): floor_y = value; _refresh_geometry()
@export_group("可替换环境素材")
## 完整场景图；按原图地面基线对齐现有行走平面。
@export var background_texture: Texture2D:
	set(value): background_texture = value; queue_redraw()
@export_range(0.5, 0.98) var background_floor_ratio: float = 0.86:
	set(value): background_floor_ratio = value; queue_redraw()
@export var wall_texture: Texture2D:
	set(value): wall_texture = value; queue_redraw()
@export var floor_texture: Texture2D:
	set(value): floor_texture = value; queue_redraw()
@export var background_color: Color = Color(0.09, 0.13, 0.18):
	set(value): background_color = value; queue_redraw()
@export var reference_layout: bool = false:
	set(value): reference_layout = value; queue_redraw()


func _ready() -> void:
	_refresh_geometry()

func _refresh_geometry() -> void:
	if not is_node_ready(): return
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
	if background_texture != null:
		var image_size := background_texture.get_size()
		var split := image_size.y * background_floor_ratio
		draw_texture_rect_region(background_texture, Rect2(0, 0, room_size.x, floor_y), Rect2(0, 0, image_size.x, split))
		draw_texture_rect_region(background_texture, Rect2(0, floor_y, room_size.x, room_size.y - floor_y), Rect2(0, split, image_size.x, image_size.y - split))
		return
	if wall_texture != null or floor_texture != null:
		draw_rect(Rect2(Vector2.ZERO, room_size), background_color)
		if wall_texture != null: draw_texture_rect(wall_texture, Rect2(0, 0, room_size.x, floor_y), true)
		if floor_texture != null: draw_texture_rect(floor_texture, Rect2(0, floor_y, room_size.x, room_size.y - floor_y), true)
		return
	if reference_layout:
		_draw_reference_room()
		return
	draw_rect(Rect2(Vector2.ZERO, room_size), background_color)
	for x in range(0, int(room_size.x), 160):
		draw_line(Vector2(x, 0), Vector2(x, floor_y), Color(0.16, 0.21, 0.27))
	draw_rect(Rect2(0, floor_y, room_size.x, room_size.y - floor_y), Color(0.15, 0.20, 0.25))
	draw_line(Vector2(0, floor_y), Vector2(room_size.x, floor_y), Color(0.4, 0.65, 0.68), 3.0)

func layout_point(key: StringName, fallback: Vector2) -> Vector2:
	var marker := get_node_or_null("LayoutPoints/" + str(key)) as Marker2D
	return marker.position if marker != null else fallback

func surface_y(_x: float, _route: int = 0) -> float:
	return floor_y

func _draw_reference_room() -> void:
	draw_rect(Rect2(Vector2.ZERO, room_size), Color("313b35"))
	draw_rect(Rect2(35, 120, room_size.x - 70, floor_y - 120), Color("777b65"))
	draw_rect(Rect2(35, floor_y - 70, room_size.x - 70, 70), Color("445d54"))
	draw_line(Vector2(35, floor_y - 70), Vector2(room_size.x - 35, floor_y - 70), Color("9c9c7b"), 5)
	var carpet := floor_number == 4
	draw_rect(Rect2(35, floor_y, room_size.x - 70, room_size.y - floor_y), Color("59483f") if carpet else Color("53665e"))
	if carpet:
		for x in range(50, int(room_size.x - 35), 65):
			for y in range(int(floor_y + 12), int(room_size.y), 38):
				draw_line(Vector2(x - 3, y), Vector2(x + 3, y), Color("8b7861"), 2)
	else:
		for y in range(int(floor_y), int(room_size.y), 38):
			draw_line(Vector2(35, y), Vector2(room_size.x - 35, y), Color("89917a"), 3)
			for x in range(35, int(room_size.x - 35), 110): draw_line(Vector2(x + (55 if y % 76 else 0), y), Vector2(x + (55 if y % 76 else 0), minf(y + 38, room_size.y)), Color("89917a"), 2)
	draw_line(Vector2(35, 180), Vector2(room_size.x - 35, 180), Color("a4a18a"), 6)
	for i in range(15):
		var x := 90.0 + fmod(i * 317.0, room_size.x - 150)
		draw_line(Vector2(x, 220 + i % 4 * 35), Vector2(x + 15, 250 + i % 4 * 35), Color(0.3, 0.33, 0.26, 0.25), 3)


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
