@tool
extends RefCounted

static func validate_room(room: Node, catalog: HotelRoomCatalog) -> PackedStringArray:
	var errors := PackedStringArray()
	if not room is HotelRoom:
		errors.append("请先打开一个继承BaseRoom的房间场景。")
		return errors
	if room.room_id.is_empty() or not catalog.rooms.has(room.room_id):
		errors.append("房间ID未登记到Data/World/Rooms.tres。")
	if room.room_size.x < 300 or room.floor_y <= 56 or room.floor_y > room.room_size.y:
		errors.append("房间尺寸或地面高度无效。")
	if not room.has_node("SpawnPoints/Default"):
		errors.append("缺少SpawnPoints/Default出生点。")
	var ids := {}
	for node in room.get_node("Contents").get_children():
		if "instance_id" in node:
			if node.instance_id.is_empty() or ids.has(node.instance_id):
				errors.append("重复或空的物品实例ID：" + str(node.name))
			ids[node.instance_id] = true
			if node.position.x < 14 or node.position.x > room.room_size.x - 14:
				errors.append("物品越出房间：" + str(node.name))
	for marker in room.get_node("SpawnPoints").get_children():
		if marker is Marker2D and not room.validate_spawn(marker.name):
			errors.append("出生点越界：" + str(marker.name))
	for passage in room.get_passages():
		if not catalog.rooms.has(passage.target_room_id):
			errors.append("入口目标未登记：" + str(passage.name))
			continue
		var target: Node = catalog.rooms[passage.target_room_id].instantiate()
		if not target.has_node("SpawnPoints/" + str(passage.target_spawn_id)):
			errors.append("目标出生点不存在：" + str(passage.name))
		target.free()
	return errors
