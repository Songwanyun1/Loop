extends Control
var controller: Node
func _draw() -> void:
	if controller == null or get_tree().paused or controller.loop.busy: return
	var record: Dictionary = controller.record
	if record.is_empty(): return
	var transform := get_viewport().get_canvas_transform()
	if controller.should_outline():
		var origin: Vector2 = transform * controller.monster_point()
		var scale_factor := transform.x.length()
		draw_set_transform(origin, 0, Vector2(float(record.facing) * scale_factor, scale_factor))
		var color: Color = controller.definition.outline_color
		draw_arc(Vector2(6, -119), 14, 0, TAU, 32, color, 2, true)
		draw_polyline(PackedVector2Array([Vector2(-6, -106), Vector2(-13, -74), Vector2(-17, -40)]), color, 2, true)
		draw_polyline(PackedVector2Array([Vector2(14, -106), Vector2(25, -71), Vector2(31, -37)]), color, 2, true)
		draw_polyline(PackedVector2Array([Vector2(-4, -104), Vector2(-9, -65), Vector2(-18, 0)]), color, 2, true)
		draw_polyline(PackedVector2Array([Vector2(10, -104), Vector2(14, -64), Vector2(22, 0)]), color, 2, true)
		draw_set_transform(Vector2.ZERO)
	if record.mode == "grab":
		var t: float = controller.grab_progress()
		var tint := Color(0.5, 0.08, 0.06, (0.12 + 0.15 * sin(t * PI)) * t)
		draw_rect(Rect2(Vector2.ZERO, size), tint)
		var center: Vector2 = transform * (controller.player.global_position + Vector2(0, -32))
		for side in [-1, 1]:
			var start := center + Vector2(side * (160 - t * 105), -110 + sin(t * 17) * 5)
			draw_polyline(PackedVector2Array([start, center + Vector2(side * 30, -12), center + Vector2(side * 8, 8)]), Color(0.12, 0.13, 0.11, 0.85), 10, true)
		var frames: Array[Texture2D] = controller.definition.grab_frames
		if not frames.is_empty():
			var index := mini(frames.size() - 1, int(t * frames.size()))
			if frames[index] != null: draw_texture_rect(frames[index], Rect2(center - Vector2(140, 170), Vector2(280, 240)), false)
