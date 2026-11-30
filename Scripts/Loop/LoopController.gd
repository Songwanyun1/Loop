extends Node
const CORPSE_SCENE = preload("res://Scenes/World/Corpse.tscn")
var game: Node
var active_corpse: Node

signal loop_started(loop_number: int)
@export var player: CharacterBody2D
@export var respawn_point: Marker2D

func place_player_at_spawn() -> void:
	player.velocity = Vector2.ZERO
	player.global_position = respawn_point.global_position

func die(cause: String, whisper: String) -> void:
	if game.busy or game.mechanisms.won:
		return
	if game.hud.menu_open:
		game.hud.close_menu()
	game.mechanisms.reset_temporary()
	game.busy = true
	player.input_locked = true
	var inventory: Node = player.get_node("Inventory")
	var carried: Array[StringName] = inventory.unique_items()
	# 清理旧物品后才提交新尸体，防止覆盖旧记录。
	for old_corpse in game.corpse_container.get_children():
		for item_id in old_corpse.item_ids:
			game.items.return_key_item(item_id)
		old_corpse.free()
	GameState.corpse_data = {
		"position": player.global_position,
		"zone": game.world.zone,
		"items": carried.duplicate(),
		"whisper": whisper,
	}
	for item_id in carried:
		GameState.item_locations[item_id] = {"owner": "corpse"}
	inventory.clear()
	spawn_corpse()
	GameState.loop_count += 1
	if not GameState.memories.has(&"corridor_danger"):
		GameState.memories.append(&"corridor_danger")
	game.hud.show_prompt("")
	game.hud.notify("%s\n醒来以后，你仍然记得：%s" % [cause, whisper], 8.0)
	var fade: ColorRect = game.fade
	var out_tween := create_tween()
	out_tween.tween_property(fade, "color:a", 1.0, 0.25)
	await out_tween.finished
	place_player_at_spawn()
	game.world.set_location(game.world.room403_bounds(), &"room403", "403 · 第 %d 次醒来" % GameState.loop_count)
	game.monster.reset_monster()
	var in_tween := create_tween()
	in_tween.tween_property(fade, "color:a", 0.0, 0.35)
	await in_tween.finished
	game.busy = false
	player.input_locked = false
	loop_started.emit(GameState.loop_count)

func spawn_corpse() -> void:
	var corpse: Node = CORPSE_SCENE.instantiate()
	corpse.position = GameState.corpse_data.position
	corpse.item_ids.assign(GameState.corpse_data.items)
	corpse.whisper = GameState.corpse_data.whisper
	game.corpse_container.add_child(corpse)

func open_corpse(corpse: Node) -> void:
	active_corpse = corpse
	game.crafting.active_workbench = null
	game.hud.open_menu("尸体物品 · 点击取回；也可将选中背包物品存入尸体")
	game.hud.notify(corpse.whisper)
	game.hud.refresh_corpse(corpse)

func take_corpse_item(index: int) -> void:
	if not is_instance_valid(active_corpse) or index >= active_corpse.item_ids.size():
		return
	var item_id: StringName = active_corpse.item_ids[index]
	if game.inventory.add_item(item_id):
		active_corpse.item_ids.remove_at(index)
		active_corpse.store_record()
	else:
		game.hud.notify("背包或双手没有空间；可交换小件或先关闭面板放下物品。")
	game.hud.refresh_corpse(active_corpse)

func deposit_corpse_item() -> void:
	if not is_instance_valid(active_corpse):
		return
	var item_id: StringName = game.inventory.slots[game.hud.selected_slot]
	if item_id == &"":
		return
	var size_used := 0
	for id in active_corpse.item_ids:
		size_used += 2 if HotelItemCatalog.is_large(id) else 1
	if size_used + (2 if HotelItemCatalog.is_large(item_id) else 1) > 4:
		game.hud.notify("尸体四格空间不足。")
		return
	game.inventory.remove_item(item_id)
	active_corpse.item_ids.append(item_id)
	GameState.item_locations[item_id] = {"owner": "corpse"}
	active_corpse.store_record()
	game.hud.refresh_corpse(active_corpse)
