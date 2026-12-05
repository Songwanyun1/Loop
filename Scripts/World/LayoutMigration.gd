extends RefCounted

## 一次性迁移旧灰盒来源点。玩家丢下/移走的物品保持当前位置。
static func migrate(data: Dictionary, world: Node) -> void:
	if not data.get("world_flags") is Dictionary or not data.get("item_instances") is Dictionary or not data.get("player_record") is Dictionary: return
	_remove_stairwell(data)
	var revision = data.world_flags.get("layout_revision", 0)
	if (revision is int or revision is float) and revision >= 1: return
	var origins := {}
	for room_id in world.room_scenes:
		var room: Node = load(world.room_scenes[room_id]).instantiate()
		for node in room.get_node("Contents").get_children():
			if "instance_id" in node:
				origins[str(node.instance_id)] = {"room": room_id, "position": node.position}
		room.free()
	for id in data.item_instances:
		if not data.item_instances[id] is Dictionary: continue
		var item: Dictionary = data.item_instances[id]
		if not item.get("position") is Vector2 or not item.get("origin_position") is Vector2: continue
		if item.get("room_id") == "corridor_3": item.position.y = minf(item.position.y, 520)
		if item.get("origin_room") == "corridor_3": item.origin_position.y = minf(item.origin_position.y, 520)
		if not origins.has(str(id)): continue
		var origin: Dictionary = origins[str(id)]
		if item.get("owner") == "world" and item.get("room_id") == item.get("origin_room") and item.position.is_equal_approx(item.origin_position):
			item.room_id = origin.room
			item.position = origin.position
		item.origin_room = origin.room
		item.origin_position = origin.position
	# 旧柜内位置不再用于复位角色，躲藏跟随新的衣柜锚点。
	if data.player_record.get("room_id") == "corridor_3" and data.player_record.get("position") is Vector2:
		data.player_record.position.y = minf(data.player_record.position.y, 520)
	if data.get("corpse") is Dictionary and data.corpse.get("room_id") == "corridor_3" and data.corpse.get("position") is Vector2:
		data.corpse.position.y = minf(data.corpse.position.y, 520)
	if data.get("item_effects") is Array:
		for effect in data.item_effects:
			if effect is Dictionary and effect.get("room_id") == "corridor_3":
				for key in ["position", "landing"]:
					if effect.get(key) is Vector2: effect[key].y = minf(effect[key].y, 520)
	if data.world_flags.get("hiding") is Dictionary and world.room_scenes.has(StringName(data.player_record.get("room_id", ""))) and data.player_record.get("position") is Vector2:
		var room: HotelRoom = load(world.room_scenes[StringName(data.player_record.room_id)]).instantiate()
		var point := room.layout_point(&"wardrobe", data.player_record.position)
		data.player_record.position = point
		data.world_flags.hiding.x = point.x
		room.free()
	data.world_flags.erase("monster")
	data.world_flags.layout_revision = 2

# 已移除区域只在旧存档迁移中识别，实体回到相邻走廊。
static func _migrate_stair_record(record: Dictionary, room_key: String, point_key: String) -> void:
	if record.get(room_key) != "stairwell" or not record.get(point_key) is Vector2: return
	var y: float = record[point_key].y
	var room_id: StringName = &"corridor_4" if y <= 490 else (&"corridor_2" if y >= 990 else &"corridor_3")
	record[room_key] = room_id
	record[point_key] = Vector2(1120 if room_id == &"corridor_2" else 2200, 520)

static func _remove_stairwell(data: Dictionary) -> void:
	_migrate_stair_record(data.player_record, "room_id", "position")
	for item in data.item_instances.values():
		if item is Dictionary:
			_migrate_stair_record(item, "room_id", "position")
			_migrate_stair_record(item, "origin_room", "origin_position")
	if data.get("corpse") is Dictionary:
		_migrate_stair_record(data.corpse, "room_id", "position")
	if data.get("item_effects") is Array:
		for effect in data.item_effects:
			if not effect is Dictionary or effect.get("room_id") != "stairwell": continue
			_migrate_stair_record(effect, "room_id", "position")
			if effect.get("landing") is Vector2: effect.landing = effect.position
	var monster = data.world_flags.get("monster")
	if monster is Dictionary and (monster.get("room") == "stairwell" or monster.get("goal_room") == "stairwell"):
		data.world_flags.erase("monster")
	if data.world_flags.get("hiding") is Dictionary and data.world_flags.hiding.get("room") == "stairwell":
		data.world_flags.erase("hiding")
