extends Node

signal loop_started(loop_number: int)
@export var player: CharacterBody2D
@export var respawn_point: Marker2D

func place_player_at_spawn() -> void:
	player.velocity = Vector2.ZERO
	player.global_position = respawn_point.global_position

func die(cause: String, whisper: String) -> void:
	var game: Node = get_parent()
	if game.busy or game.won:
		return
	game.busy = true
	player.input_locked = true
	var inventory: Node = player.get_node("Inventory")
	var carried: Array[StringName] = inventory.unique_items()
	# 清理旧物品后才提交新尸体，防止覆盖旧记录。
	for old_corpse in game.get_node("CorpseContainer").get_children():
		for item_id in old_corpse.item_ids:
			game.return_key_item(item_id)
		old_corpse.free()
	GameState.corpse_data = {
		"position": player.global_position,
		"zone": game.zone,
		"items": carried.duplicate(),
		"whisper": whisper,
	}
	for item_id in carried:
		GameState.item_locations[item_id] = "corpse"
	inventory.clear()
	game.spawn_corpse()
	GameState.loop_count += 1
	if not GameState.memories.has(&"corridor_danger"):
		GameState.memories.append(&"corridor_danger")
	game.get_node("HUD").show_prompt("")
	game.notify("%s\n醒来以后，你仍然记得：%s" % [cause, whisper], 8.0)
	var fade: ColorRect = game.get_node("ScreenFade/Fade")
	var out_tween := create_tween()
	out_tween.tween_property(fade, "color:a", 1.0, 0.25)
	await out_tween.finished
	place_player_at_spawn()
	game.set_location(game.room403_bounds(), &"room403", "403 · 第 %d 次醒来" % GameState.loop_count)
	game.get_node("Monster").reset_monster()
	var in_tween := create_tween()
	in_tween.tween_property(fade, "color:a", 0.0, 0.35)
	await in_tween.finished
	game.busy = false
	player.input_locked = false
	loop_started.emit(GameState.loop_count)
