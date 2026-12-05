extends RefCounted

## JSON 边界：只写数据，完整验证后才能应用；临时文件提交，保留最后有效备份。
var path: String = "user://savegame.json"
var last_error: String = ""
var recovered_backup: bool = false
var rooms: Dictionary = {}
var catalog: HotelItemCatalog
var layout_world: Node

func configure(world: Node, item_catalog: HotelItemCatalog) -> void:
	layout_world = world
	catalog = item_catalog
	for id in world.room_scenes:
		var scene: PackedScene = load(world.room_scenes[id])
		var room = scene.instantiate()
		rooms[str(id)] = {"width": room.room_size.x, "floor": room.floor_y}
		room.free()

func encode(value: Variant) -> Variant:
	if value is Vector2:
		return {"$vector2": [value.x, value.y]}
	if value is Dictionary:
		var result := {}
		for key in value:
			result[str(key)] = encode(value[key])
		return result
	if value is Array:
		var result := []
		for entry in value:
			result.append(encode(entry))
		return result
	if value is StringName:
		return str(value)
	return value

func decode(value: Variant) -> Variant:
	if value is Dictionary:
		if value.size() == 1 and value.has("$vector2"):
			var xy = value["$vector2"]
			if xy is Array and xy.size() == 2 and number(xy[0]) and number(xy[1]):
				return Vector2(xy[0], xy[1])
		var result := {}
		for key in value:
			result[key] = decode(value[key])
		return result
	if value is Array:
		var result := []
		for entry in value:
			result.append(decode(entry))
		return result
	return value

func number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))

func integer_in(value: Variant, options: Array) -> bool:
	# JSON解析器将数字读为float；Array.has却区分1与1.0。
	return number(value) and value == floor(value) and int(value) in options

func valid_point(value: Variant, room_id: Variant, player_point: bool = false) -> bool:
	if not value is Vector2 or not rooms.has(str(room_id)) or not value.is_finite():
		return false
	var room: Dictionary = rooms[str(room_id)]
	return value.x >= (14 if player_point else 0) and value.x <= room.width - (14 if player_point else 0) and value.y >= (56 if player_point else 0) and value.y <= room.floor

func valid_slots(slots: Variant, instances: Dictionary, owner: String, corpse_id: String = "") -> bool:
	if not slots is Array or slots.size() != 4:
		return false
	var seen := {}
	for index in range(4):
		var id = slots[index]
		if not id is String and not id is StringName:
			return false
		if str(id).is_empty():
			continue
		if not instances.has(id):
			return false
		var record: Dictionary = instances[id]
		var definition = catalog.get_definition(record.type_id)
		if record.owner != owner or definition.record_only or definition.evidence or not definition.portable:
			return false
		if owner == "corpse" and record.get("corpse_id", "") != corpse_id:
			return false
		if definition.two_handed:
			if index not in [1, 2] or slots[1] != id or slots[2] != id:
				return false
		elif seen.has(id):
			return false
		seen[id] = true
	return true

func validate(data: Variant) -> bool:
	last_error = "存档数据不完整或包含无效状态"
	if not data is Dictionary or data.get("save_version") != 1:
		last_error = "不支持的存档版本"
		return false
	for key in ["random_results", "puzzle_flags", "world_flags", "death_memories", "corpse", "player_record", "item_instances", "item_records", "evidence_content", "passages"]:
		if not data.get(key) is Dictionary:
			return false
	if data.get("loop_initialized") != true or data.get("items_initialized") != true:
		return false
	if not data.get("item_slots") is Array or not data.get("item_effects") is Array or not data.get("evidence_ids") is Array:
		return false
	if not number(data.get("loop_number")) or data.loop_number < 1 or data.loop_number != floor(data.loop_number):
		return false
	for key in ["loop_seconds", "total_seconds", "time_scale"]:
		if not number(data.get(key)) or data[key] < 0:
			return false
	if data.time_scale <= 0 or data.time_scale > 100 or data.loop_seconds > data.total_seconds:
		return false
	var random: Dictionary = data.random_results
	for key in ["registration_day", "bp_number", "candidate", "furniture_index"]:
		if not number(random.get(key)) or random[key] != floor(random[key]):
			return false
	var candidate_rooms = ["room_403", "room_401", "room_402", "room_405", "room_301", "staff_room", "cleaning_room", "dining_room"]
	if random.registration_day < 1 or random.registration_day > 28 or random.bp_number < 0 or random.bp_number > 99 or random.candidate < 0 or random.candidate > 15:
		return false
	if random.get("room_id") != candidate_rooms[int(random.candidate) / 2] or random.furniture_index != int(random.candidate) % 2:
		return false
	var player: Dictionary = data.player_record
	if not valid_point(player.get("position"), player.get("room_id"), true) or not integer_in(player.get("facing"), [-1, 1]) or not integer_in(player.get("injury"), [0, 1, 2]):
		return false
	var instances: Dictionary = data.item_instances
	for id in instances:
		if str(id).is_empty() or not instances[id] is Dictionary:
			return false
		var record: Dictionary = instances[id]
		if not record.get("type_id") is String and not record.get("type_id") is StringName:
			return false
		var definition = catalog.get_definition(record.type_id)
		if definition == null or record.get("owner") not in ["world", "inventory", "corpse", "record", "evidence", "consumed", "destroyed", "component"]:
			return false
		if not valid_point(record.get("position"), record.get("room_id")) or not valid_point(record.get("origin_position"), record.get("origin_room")):
			return false
		if not record.get("enabled") is bool or not number(record.get("remaining")) or record.remaining < 0 or not number(record.get("uses_left")) or record.uses_left != floor(record.uses_left):
			return false
		if (definition.max_uses < 0 and record.uses_left != -1) or (definition.max_uses >= 0 and (record.uses_left < 0 or record.uses_left > definition.max_uses)):
			return false
		if record.type_id == "alarm":
			if not number(record.get("alarm_delay", 8)) or record.get("alarm_delay", 8) < 1 or record.get("alarm_delay", 8) > 60:
				return false
			if record.get("alarm_phase", "idle") not in ["idle", "countdown", "ringing"] or not number(record.get("alarm_left", 0)) or record.get("alarm_left", 0) < 0 or record.get("alarm_left", 0) > 60:
				return false
		if record.owner == "record" and (not definition.record_only or not data.item_records.has(record.type_id)):
			return false
		if record.has("materials"):
			if not record.materials is Array or record.materials.is_empty():
				return false
			var unique_materials := {}
			for material in record.materials:
				if not material is String and not material is StringName or unique_materials.has(material) or not instances.has(material):
					return false
				unique_materials[material] = true
				if not instances[material] is Dictionary or instances[material].get("owner") != "component" or instances[material].get("container_id") != id:
					return false
		if record.owner == "inventory" and not data.get("item_slots", []).has(id):
			return false
		if record.owner == "component":
			var parent = record.get("container_id", "")
			if not parent is String and not parent is StringName or str(parent).is_empty():
				return false
			var child = id
			var visited := {str(id): true}
			while not str(parent).is_empty():
				if visited.has(parent) or not instances.has(parent) or not instances[parent] is Dictionary:
					return false
				visited[parent] = true
				var container: Dictionary = instances[parent]
				if not container.get("materials") is Array or not container.materials.has(child) or container.get("owner") in ["consumed", "destroyed"]:
					return false
				child = parent
				parent = container.get("container_id", "") if container.get("owner") == "component" else ""
	if not valid_slots(data.get("item_slots"), instances, "inventory"):
		return false
	var corpse: Dictionary = data.corpse
	if not corpse.is_empty():
		if not corpse.get("id") is String and not corpse.get("id") is StringName:
			return false
		if str(corpse.id).is_empty() or not valid_point(corpse.get("position"), corpse.get("room_id"), true) or not corpse.get("whisper") is String or not corpse.get("cause") is String and not corpse.get("cause") is StringName:
			return false
		if not valid_slots(corpse.get("slots"), instances, "corpse", str(corpse.id)):
			return false
		if not number(corpse.get("loop_number")) or corpse.loop_number < 1 or corpse.loop_number >= data.loop_number or corpse.loop_number != floor(corpse.loop_number):
			return false
	for id in instances:
		var record: Dictionary = instances[id]
		if record.owner == "corpse":
			if corpse.is_empty() or record.get("corpse_id") != corpse.id:
				return false
			if not catalog.get_definition(record.type_id).record_only and not corpse.slots.has(id):
				return false
	for type_id in data.item_records:
		var matches := 0
		for record in instances.values():
			if record.owner == "record" and record.type_id == type_id:
				matches += 1
		if matches != 1:
			return false
	for passage in data.passages.values():
		if not passage is Dictionary or passage.get("kind") not in ["door", "stairs"] or not integer_in(passage.get("state"), [0, 1]):
			return false
	if not data.get("evidence_ids") is Array or not data.get("item_effects") is Array:
		return false
	for id in data.evidence_ids:
		if not id is String and not id is StringName or str(id).is_empty():
			return false
	for entry in data.evidence_content.values():
		if not entry is Dictionary or not entry.get("title") is String or not entry.get("body") is String:
			return false
	for entry in data.death_memories.values():
		if not entry is Dictionary or not entry.get("title") is String or not entry.get("body") is String:
			return false
	for value in data.puzzle_flags.values():
		if not value is bool:
			return false
	for id in data.death_memories:
		if not data.evidence_content.has(id) or not data.evidence_ids.has(id):
			return false
	for effect in data.item_effects:
		if not effect is Dictionary or effect.get("kind") not in ["glass", "bottle_flight"] or not valid_point(effect.get("position"), effect.get("room_id")):
			return false
		if effect.kind == "bottle_flight" and (not valid_point(effect.get("landing"), effect.room_id) or not number(effect.get("flight_left")) or effect.flight_left < 0):
			return false
	if not validate_mechanisms(data):
		return false
	if not validate_monster(data):
		return false
	last_error = ""
	return true

func validate_mechanisms(data: Dictionary) -> bool:
	var flags: Dictionary = data.world_flags
	if flags.has("photo_layout"):
		var layout = flags.photo_layout
		if not layout is Array or layout.size() != 3:
			return false
		var used := {}
		for slot in layout:
			if not slot is Array or slot.size() != 2 or not integer_in(slot[0], [-1, 0, 1, 2]) or not slot[1] is bool:
				return false
			if slot[0] >= 0:
				if used.has(int(slot[0])):
					return false
				used[int(slot[0])] = true
	if flags.has("exit_progress") and (not number(flags.exit_progress) or flags.exit_progress < 0 or flags.exit_progress > 30):
		return false
	for key in ["escaped", "alarm_tutorial_seen"]:
		if flags.has(key) and not flags[key] is bool:
			return false
	if flags.get("escaped", false) and not (data.puzzle_flags.get("photo_402", false) and data.puzzle_flags.get("cabinet_staff", false) and data.puzzle_flags.get("record_2f", false)):
		return false
	return true

func validate_monster(data: Dictionary) -> bool:
	var flags: Dictionary = data.world_flags
	if flags.has("hiding"):
		var hiding = flags.hiding
		if not hiding is Dictionary or hiding.get("room") != data.player_record.room_id or not number(hiding.get("x")) or not rooms.has(hiding.get("room")) or hiding.x < 14 or hiding.x > rooms[hiding.room].width - 14:
			return false
	if not flags.has("monster"): return true
	var monster = flags.monster
	if not monster is Dictionary or not rooms.has(monster.get("room")) or not rooms.has(monster.get("goal_room")):
		return false
	if monster.get("mode") not in ["patrol", "investigate", "chase", "windup", "search", "leaving", "emerging", "grab", "repelled", "cooldown"] or not integer_in(monster.get("facing"), [-1, 1]) or not monster.get("fatal") is bool:
		return false
	for key in ["x", "goal_x", "timer", "grace", "lost", "search_left", "patrol_leg"]:
		if not number(monster.get(key)) or monster[key] < 0: return false
	if monster.x > rooms[monster.room].width or monster.goal_x > rooms[monster.goal_room].width or monster.timer > 120 or monster.grace > 60 or monster.search_left > 60 or monster.patrol_leg != floor(monster.patrol_leg):
		return false
	if not number(monster.get("portal_left", 0)) or monster.get("portal_left", 0) < 0 or monster.get("portal_left", 0) > 10: return false
	if monster.has("stair_route") and not integer_in(monster.stair_route, [0, 1]): return false
	return true

func read_file(file_path: String) -> Dictionary:
	if not FileAccess.file_exists(file_path):
		last_error = "尚无存档"
		return {}
	var file := FileAccess.open(file_path, FileAccess.READ)
	if file == null:
		last_error = "无法读取存档"
		return {}
	if file.get_length() > 16 * 1024 * 1024:
		last_error = "存档体积异常"
		return {}
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		last_error = "存档 JSON 损坏"
		return {}
	var data = decode(parser.data)
	if data is Dictionary and is_instance_valid(layout_world):
		preload("res://Scripts/World/LayoutMigration.gd").migrate(data, layout_world)
	return data if validate(data) else {}

func load_game() -> Dictionary:
	recovered_backup = false
	var data := read_file(path)
	if data.is_empty():
		var primary_error := last_error
		data = read_file(path + ".bak")
		recovered_backup = not data.is_empty()
		if data.is_empty():
			last_error = primary_error
	return data

func save_game(data: Dictionary) -> bool:
	if not validate(data):
		return false
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		last_error = "存档目录不可写"
		return false
	file.store_string(JSON.stringify(encode(data), "\t"))
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK or read_file(temporary).is_empty():
		last_error = "临时存档写入失败"
		return false
	# 不把损坏的主档覆盖到有效备份上。
	if FileAccess.file_exists(path) and not read_file(path).is_empty():
		if DirAccess.copy_absolute(path, path + ".bak") != OK:
			last_error = "无法建立存档备份，旧档已保留"
			return false
	if FileAccess.file_exists(path) and DirAccess.remove_absolute(path) != OK:
		last_error = "无法替换旧存档"
		return false
	if DirAccess.rename_absolute(temporary, path) != OK:
		if FileAccess.file_exists(path + ".bak"):
			DirAccess.copy_absolute(path + ".bak", path)
		last_error = "无法提交存档"
		return false
	last_error = ""
	return true
