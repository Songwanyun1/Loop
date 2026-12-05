@tool
extends HotelInteractable

## 系统 3｜静态阅读内容；不负责密码与谜题判定。
@export var title: String = "便笺"
@export_multiline var body: String = ""
@export var evidence_id: StringName
@export var artwork: Texture2D = preload("res://Art/Imported/Props/note.png")


func _ready() -> void:
	super()
	$Label.text = display_name


func interact(controller: Node) -> bool:
	return controller.open_reading(self, title, body, evidence_id)


func _draw() -> void:
	if artwork != null:
		draw_texture_rect(artwork, Rect2(-22, -48, 44, 34), false)
		return
	draw_rect(Rect2(-44, -58, 88, 12), Color(0.55, 0.38, 0.23))
	draw_rect(Rect2(-36, -46, 9, 46), Color(0.35, 0.24, 0.16))
	draw_rect(Rect2(27, -46, 9, 46), Color(0.35, 0.24, 0.16))
	draw_rect(Rect2(-18, -72, 36, 14), Color(0.94, 0.89, 0.73))
