extends RefCounted

## 单区域加载下的房间图，怪物逻辑位置不依赖当前场景节点。
var rooms: Dictionary = {}
var edges: Dictionary = {}
var state: Node

func configure(world: Node, game_state: Node) -> void:
	state = game_state
	for id in world.room_scenes:
		var room: HotelRoom = load(world.room_scenes[id]).instantiate()
		var spawns := {}
		for point in room.get_node("SpawnPoints").get_children():
			if point is Marker2D: spawns[str(point.name)] = point.position.x
		rooms[str(id)] = {"width": room.room_size.x, "floor": room.floor_y, "level": room.floor_number, "spawns": spawns}
		edges[str(id)] = []
		for passage in room.get_node("Passages").get_children():
			if not passage is HotelPassage: continue
			edges[str(id)].append({"to": str(passage.target_room_id), "x": passage.position.x, "spawn": str(passage.target_spawn_id), "id": str(passage.passage_id), "default": passage.get_default_state()})
		room.free()
	for id in edges:
		for edge in edges[id]:
			edge["to_x"] = float(rooms[edge.to].spawns.get(edge.spawn, 300.0))

func passable(edge: Dictionary) -> bool:
	return state.get_passage_state(StringName(edge.id), int(edge.default)) == 0

func path(start: String, end: String) -> Array:
	if start == end: return []
	if not rooms.has(start) or not rooms.has(end): return []
	var queue: Array = [start]
	var previous := {start: ""}
	var steps := {}
	while not queue.is_empty():
		var room: String = queue.pop_front()
		for edge in edges[room]:
			if not passable(edge) or previous.has(edge.to): continue
			previous[edge.to] = room
			steps[edge.to] = edge
			if edge.to == end:
				var result: Array = []
				var cursor: String = end
				while cursor != start:
					result.push_front(steps[cursor])
					cursor = previous[cursor]
				return result
			queue.append(edge.to)
	return []

func sound_distance(start: String, start_x: float, end: String, end_x: float, portal_cost: float) -> float:
	if start == end: return absf(start_x - end_x)
	var route := path(start, end)
	if route.is_empty(): return INF
	var distance := 0.0
	var x := start_x
	for edge in route:
		distance += absf(x - float(edge.x)) + portal_cost
		x = float(edge.to_x)
	return distance + absf(x - end_x)

func surface_y(room: String, _x: float, _route: int = 0) -> float:
	return rooms[room].floor
