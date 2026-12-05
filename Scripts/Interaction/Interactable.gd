@tool
class_name HotelInteractable
extends Area2D

## 系统 3｜交互与线索：交互对象共同基类，约定提示、条件和操作入口。
## 具体操作由对象交给所属系统，证据发现记录交给 GameState。
@export var display_name: String = "可交互对象"
@export var action_text: String = "调查"
var selected: bool = false


func _ready() -> void:
	draw.connect(_draw_selection)


func get_prompt() -> String:
	return "按 E %s · %s" % [action_text, display_name]


func interact(_controller: Node) -> bool:
	return false


func is_available(player: CharacterBody2D) -> bool:
	return is_inside_tree() and not is_queued_for_deletion() and get_overlapping_bodies().has(player)


func set_selected(value: bool) -> void:
	if selected != value:
		selected = value
		queue_redraw()


func _draw_selection() -> void:
	if selected and not Engine.is_editor_hint():
		draw_arc(Vector2(0, -8), 28, 0, TAU, 40, Color(1, 0.85, 0.5), 3, true)
