extends HotelInteractable

var item_ids: Array[StringName] = []
var whisper: String = ""

func get_interaction_priority() -> int:
	return 5 if not item_ids.is_empty() else -1

func get_prompt(_player: Node) -> String:
	return "[E] 搜索上一轮的自己 · %s" % ("携带撬棍" if not item_ids.is_empty() else "物品已取走")

func can_interact(player: Node) -> bool:
	return not player.input_locked

func interact(player: Node) -> void:
	if not can_interact(player):
		return
	player.game.notify(whisper)
	for item_id in item_ids.duplicate():
		if player.get_node("Inventory").add_item(item_id):
			item_ids.erase(item_id)
	GameState.corpse_data["items"] = item_ids.duplicate()
