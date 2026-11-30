extends Node
## world 系统；由 Main 注入运行时依赖。
var game: Node
var zone: StringName = &"room403"
var location_title: String = "403 · 醒来的房间"

func room403_bounds() -> Rect2:
	return game.hotel.get_node("Floor4/Rooms/Room403").get_camera_bounds()

func floor_bounds(floor_number: int) -> Rect2:
	return Rect2(Vector2(0, (4 - floor_number) * 1000), Vector2(1280, 720))

func zone_bounds(id: StringName) -> Rect2:
	if str(id).begins_with("floor"):
		return floor_bounds(int(str(id).trim_prefix("floor")))
	for floor_node in game.hotel.get_children():
		for room in floor_node.get_node("Rooms").get_children():
			if room.room_id == id:
				return room.get_camera_bounds()
	return floor_bounds(4)

func set_location(bounds: Rect2, new_zone: StringName, title: String) -> void:
	zone = new_zone
	location_title = title
	var camera: Camera2D = game.player.get_node("Camera2D")
	camera.zoom = Vector2(1.34, 1.34) if bounds.size.x < 1280 else Vector2.ONE
	camera.limit_left = int(bounds.position.x)
	camera.limit_top = int(bounds.position.y)
	camera.limit_right = int(bounds.end.x)
	camera.limit_bottom = int(bounds.end.y)
	camera.reset_smoothing()
	camera.force_update_scroll()
	game.hud.refresh_objective()

func travel_to(pos: Vector2, bounds: Rect2, new_zone: StringName, title: String) -> void:
	if game.busy or game.mechanisms.won or game.hud.menu_open:
		return
	game.busy = true
	game.player.input_locked = true
	game.hud.show_prompt("")
	var tween := create_tween()
	tween.tween_property(game.fade, "color:a", 1.0, 0.12)
	await tween.finished
	game.player.global_position = pos
	game.player.velocity = Vector2.ZERO
	set_location(bounds, new_zone, title)
	game.monster.protect_entry()
	tween = create_tween()
	tween.tween_property(game.fade, "color:a", 0.0, 0.12)
	await tween.finished
	game.busy = false
	game.player.input_locked = false
