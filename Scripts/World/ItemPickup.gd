extends HotelInteractable

@export var item_instance_id: StringName
@export var item_definition: Resource

func get_interaction_priority() -> int:
	return 5

func get_prompt(_player: Node) -> String:
	return "[E] 拾取撬棍（占双手）"

func can_interact(player: Node) -> bool:
	return not player.input_locked

func interact(player: Node) -> void:
	if not can_interact(player):
		return
	if player.get_node("Inventory").add_item(item_instance_id):
		player.game.notify("拿到了撬棍。去三楼寻找打开二楼出口的办法。")
		hide()
		queue_free()
	else:
		player.game.notify("双手需要腾出空间。按 Q 放下物品。")
