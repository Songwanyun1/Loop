extends Node
## items 系统；由 Main 注入运行时依赖。
var game: Node
const PICKUP_SCENE = preload("res://Scenes/Items/ItemPickup.tscn")
var origins: Dictionary = {}
var pickup_origin: Vector2

func spawn_pickup(pos: Vector2, item_id: StringName = &"crowbar_01") -> Node:
	var pickup: Node = PICKUP_SCENE.instantiate()
	pickup.item_instance_id = item_id
	pickup.item_definition = HotelItemCatalog.definition(item_id)
	game.hotel.add_child(pickup)
	pickup.global_position = pos
	GameState.item_locations[item_id] = {"owner": "world", "position": pos}
	return pickup

func drop_carried_item() -> void:
	var inventory: Node = game.inventory
	var index: int = game.hud.selected_slot
	var item_id: StringName = inventory.slots[index]
	if item_id == &"":
		var carried: Array[StringName] = inventory.unique_items()
		if carried.is_empty():
			game.hud.notify("没有可放下的物品。")
			return
		item_id = carried[0]
	inventory.remove_item(item_id)
	var bounds: Rect2 = game.world.zone_bounds(game.world.zone)
	var pos: Vector2 = game.player.global_position + Vector2(40, 0)
	pos.x = clampf(pos.x, bounds.position.x + 40.0, bounds.end.x - 40.0)
	spawn_pickup(pos, item_id)
	game.hud.notify("%s 留在地上，跨循环保留。" % HotelItemCatalog.item_name(item_id))

func return_key_item(item_id: StringName) -> void:
	if HotelItemCatalog.definition(item_id) != null and origins.has(item_id):
		spawn_pickup(origins[item_id], item_id)

func initialize() -> void:
	for pickup in get_tree().get_nodes_in_group("pickups"):
		if not game.is_ancestor_of(pickup):
			continue
		origins[pickup.item_instance_id] = pickup.global_position
		GameState.item_locations[pickup.item_instance_id] = {"owner": "world", "position": pickup.global_position}
	var bench: Node = game.interaction.actions["Workbench"]
	origins[&"boundknife_01"] = bench.global_position + Vector2(-45, 0)
	origins[&"spear_01"] = bench.global_position + Vector2(45, 0)
	pickup_origin = origins[&"crowbar_01"]
