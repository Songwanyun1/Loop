extends Node

## 系统 2｜独立区域切换与通行编排。只替换 Hotel 下的房间，保留 Player 和 HUD。
## 目标选择、E/R 输入和提示由 Interaction 统一处理。
## 保留范围、通行状态、目标与重复请求验证。
## 后续换房恢复由各系统按 ID 应用记录，不将持续状态仅保存在待卸载的房间节点。
signal room_changed(room: HotelRoom)
signal travel_failed(reason: String)
signal travel_finished

@export var initial_room_id: StringName = &"room_403"
@export var initial_spawn_id: StringName = &"Default"
@export var room_catalog: HotelRoomCatalog = preload("res://Data/World/Rooms.tres")
## 运行时路径索引；保留既有存档、导航与回归接口。
var room_scenes: Dictionary[StringName, String] = {}

var items: Node
var current_room: HotelRoom
var transitioning: bool = false
var _container: Node2D
var _player: CharacterBody2D
var _hud: CanvasLayer
var _game_state: Node


func configure(container: Node2D, player: CharacterBody2D, hud: CanvasLayer) -> void:
	for id in room_catalog.rooms:
		room_scenes[id] = room_catalog.rooms[id].resource_path
	_container = container
	_player = player
	_hud = hud
	_game_state = get_node("/root/GameState")
	_game_state.passage_state_changed.connect(_on_passage_state_changed)
	var room := _prepare_room(initial_room_id, initial_spawn_id)
	if room == null:
		_player.set_control_enabled(false)
		return
	_install_room(room, initial_spawn_id)


func request_travel(passage: HotelPassage) -> bool:
	if get_tree().paused or transitioning or not is_instance_valid(current_room) or not _player.control_enabled:
		return false
	if not is_instance_valid(passage) or not current_room.get_passages().has(passage):
		return false
	# 不能用外部直接调用绕过入口范围与状态检查。
	if not passage.get_overlapping_bodies().has(_player):
		return false
	if not passage.can_travel() and passage.get_kind() == &"door" and not passage.required_item.is_empty():
		if items == null or not items.has_held_type(passage.required_item):
			_fail("请手持对应钥匙")
			return false
		_game_state.set_passage_state(passage.passage_id, 0)
	if not passage.can_travel() and passage.get_kind() == &"door" and not passage.required_card.is_empty():
		if items == null or not items.has_record(passage.required_card):
			_fail("需要对应房卡：%s" % passage.display_name)
			return false
		_game_state.set_passage_state(passage.passage_id, 0)
	if not passage.can_travel():
		_fail(passage.get_blocked_reason())
		return false
	transitioning = true
	_change_room.call_deferred(passage.target_room_id, passage.target_spawn_id)
	return true


func _change_room(room_id: StringName, spawn_id: StringName) -> void:
	# 先验证目标，失败时不卸载当前房间，也不留下黑屏或输入锁。
	var next_room := _prepare_room(room_id, spawn_id)
	if next_room == null:
		transitioning = false
		return
	var was_enabled: bool = _player.control_enabled
	_player.set_control_enabled(false)
	_hud.show_interaction_prompt("")
	await _hud.fade_to(1.0)
	_install_room(next_room, spawn_id)
	await get_tree().physics_frame
	await _hud.fade_to(0.0)
	_player.set_control_enabled(was_enabled)
	transitioning = false
	travel_finished.emit()


func _prepare_room(room_id: StringName, spawn_id: StringName) -> HotelRoom:
	if not room_scenes.has(room_id) or not ResourceLoader.exists(room_scenes[room_id], "PackedScene"):
		_fail("目标区域不存在：%s" % room_id)
		return null
	var scene := load(room_scenes[room_id]) as PackedScene
	if scene == null:
		_fail("目标区域无法加载：%s" % room_id)
		return null
	var instance := scene.instantiate()
	if not instance is HotelRoom:
		instance.free()
		_fail("目标场景没有继承 BaseRoom：%s" % room_id)
		return null
	var room := instance as HotelRoom
	if room.room_id != room_id or not room.validate_spawn(spawn_id):
		room.free()
		_fail("区域 ID 或出生点配置无效：%s / %s" % [room_id, spawn_id])
		return null
	return room


func _install_room(room: HotelRoom, spawn_id: StringName) -> void:
	_hud.clear_notice()
	if is_instance_valid(current_room):
		_container.remove_child(current_room)
		current_room.queue_free()
	current_room = room
	_container.add_child(room)
	room.apply_world_state(_game_state)
	_player.place_in_room(room.get_spawn_point(spawn_id).global_position, room.get_camera_bounds())
	_hud.show_room(room.display_name, room.floor_number)
	room_changed.emit(room)


func _on_passage_state_changed(_passage_id: StringName) -> void:
	_hud.clear_notice()
	if is_instance_valid(current_room):
		current_room.apply_world_state(_game_state)


func _fail(reason: String) -> void:
	if is_instance_valid(_hud):
		_hud.show_notice(reason)
	travel_failed.emit(reason)


func restore_location(room_id: StringName, point: Vector2 = Vector2.INF) -> bool:
	# Loop重生/读档专用，仍先验证目标，正常通行不能绕过门锁。
	var room := _prepare_room(room_id, &"Default")
	if room == null:
		return false
	if point != Vector2.INF and (not point.is_finite() or point.x < 14 or point.x > room.room_size.x - 14 or point.y < 56 or point.y > room.floor_y):
		room.free()
		return false
	_install_room(room, &"Default")
	if point != Vector2.INF:
		_player.place_in_room(room.to_global(point), room.get_camera_bounds())
	return true
