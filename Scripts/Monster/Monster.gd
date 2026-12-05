extends CharacterBody2D

## 系统6怪物表现；位置和状态由MonsterController的持久记录驱动。
var definition: HotelMonsterDefinition
var facing: int = 1
var phase: float = 0
var stride: float = 0
var action: String = "patrol"

func present(settings: HotelMonsterDefinition, direction: int, kind: String, elapsed: float, moving: bool) -> void:
	definition = settings
	facing = direction
	action = kind
	phase = elapsed
	stride = sin(elapsed * 7) * 9 if moving else 0
	queue_redraw()

func _draw() -> void:
	if definition == null: return
	draw_set_transform(Vector2.ZERO, 0, Vector2(facing, 1))
	var texture: Texture2D = definition.body_texture
	if definition.animation_frames != null:
		var animation: StringName = definition.animation_names.get(StringName(action), &"idle")
		var frames: SpriteFrames = definition.animation_frames
		if frames.has_animation(animation) and frames.get_frame_count(animation) > 0:
			var index := int(phase * frames.get_animation_speed(animation))
			index = posmod(index, frames.get_frame_count(animation)) if frames.get_animation_loop(animation) else mini(index, frames.get_frame_count(animation) - 1)
			texture = frames.get_frame_texture(animation, index)
	if texture != null:
		draw_texture_rect(texture, Rect2(Vector2(-definition.artwork_size.x / 2, -definition.artwork_size.y), definition.artwork_size), false)
	else:
		var body := definition.patrol_color
		draw_line(Vector2(-7, -68), Vector2(-14 + stride, 0), body, 10, true)
		draw_line(Vector2(8, -68), Vector2(17 - stride, 0), body, 9, true)
		draw_line(Vector2(-3, -107), Vector2(0, -65), body, 22, true)
		draw_circle(Vector2(6, -119), 13, body)
		var reach := 25.0 + (sin(phase * 11) * 9 if action == "grab" else 0.0)
		draw_polyline(PackedVector2Array([Vector2(7, -100), Vector2(21, -70), Vector2(reach, -39)]), body, 8, true)
		draw_polyline(PackedVector2Array([Vector2(-7, -101), Vector2(-19, -73), Vector2(-12, -35)]), body, 7, true)
		draw_arc(Vector2(6, -119), 13, -2.8, 1.1, 16, Color("65705c"), 1.5, true)
	if action == "repelled":
		draw_arc(Vector2(6, -110), 23 + sin(phase * 15) * 4, -2.8, 0.3, 18, Color("c7b884"), 2, true)
	elif action == "windup":
		draw_line(Vector2(15, -95), Vector2(38, -62), Color("b49a78"), 4, true)
		draw_arc(Vector2(6, -110), 24, -1.6, 0.2, 12, Color("b49a78"), 2, true)
	draw_set_transform(Vector2.ZERO)
