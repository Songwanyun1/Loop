class_name HotelInteractable
extends Area2D
## 门、道具、尸体、机关共用的交互入口。

@export var persistent_id: StringName
@export var prompt: String = "交互"


func get_interaction_priority() -> int:
	return 0


func get_prompt(_player: Node) -> String:
	return prompt


func can_interact(_player: Node) -> bool:
	return false


func interact(_player: Node) -> void:
	pass
