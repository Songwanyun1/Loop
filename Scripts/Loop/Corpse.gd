extends HotelInteractable
var item_ids: Array[StringName] = []
var whisper: String = ""

func get_interaction_priority() -> int:
	return 5 if not item_ids.is_empty() else -1

func get_prompt(_player: Node) -> String:
	return "[E] 搜索上一轮的自己 · %d 件物品" % item_ids.size()

func can_interact(player: Node) -> bool:
	return not player.input_locked

func interact(player: Node) -> void:
	if can_interact(player):
		player.game.loop.open_corpse(self)

func store_record() -> void:
	GameState.corpse_data["items"] = item_ids.duplicate()
