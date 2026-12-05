extends Control
const ARTWORK = preload("res://Art/Imported/Props/alarm.png")
var seconds: float = 8
func _draw() -> void:
	var image_size := ARTWORK.get_size()
	var extent := image_size * minf(size.x / image_size.x, (size.y - 25) / image_size.y)
	draw_texture_rect(ARTWORK, Rect2((size - extent) / 2 - Vector2(0, 10), extent), false)
	draw_string(ThemeDB.fallback_font, Vector2(size.x / 2 - 24, size.y - 4), "%02d 秒" % int(seconds), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("e6cb88"))
