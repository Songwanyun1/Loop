@tool
extends HotelInteractable

@export var item_instance_id: StringName
@export var item_definition: HotelItemDefinition

func _ready() -> void:
	if item_definition != null:
		$Label.text = item_definition.display_name + (" · 双手" if item_definition.large else "")
		$Placeholder.color = item_definition.tint
		if not item_definition.large:
			$Placeholder.polygon = PackedVector2Array([Vector2(-18, -18), Vector2(18, -18), Vector2(18, 18), Vector2(-18, 18)])

func get_interaction_priority() -> int:
	return 5

func get_prompt(_player: Node) -> String:
	return "[E] 拾取 %s%s" % [HotelItemCatalog.item_name(item_instance_id), "（占双手）" if HotelItemCatalog.is_large(item_instance_id) else ""]

func can_interact(player: Node) -> bool:
	return not player.input_locked

func interact(player: Node) -> void:
	if not can_interact(player):
		return
	if player.get_node("Inventory").add_item(item_instance_id):
		player.game.hud.notify("拿到 %s。小件可点击背包格交换，大件占双手。" % HotelItemCatalog.item_name(item_instance_id))
		hide()
		queue_free()
	else:
		player.game.hud.notify("空间不足或双手被占用。选中物品按 Q 放下，或点击两个小件槽位交换。")
