extends Node

## 系统7主线装配和场景入口；三题的判定各自独立。
signal peek_opened(viewport: SubViewport, room_id: StringName)
const Point = preload("res://Scripts/Mechanisms/MechanismPoint.gd")
const PointScene = preload("res://Scenes/Puzzles/MechanismPoint.tscn")
const SEARCH_ROOMS = [&"room_403", &"room_401", &"room_402", &"room_405", &"room_301", &"staff_room", &"cleaning_room", &"dining_room"]
@export var definition: HotelMainlineDefinition = preload("res://Data/Puzzles/Mainline.tres")
var main: Node
var state: Node
var items: Node
var world: Node
var loop: Node
var window: CanvasLayer
var photo = preload("res://Scripts/Mechanisms/PhotoPuzzle.gd").new()
var cabinet = preload("res://Scripts/Mechanisms/CabinetPuzzle.gd").new()
var record_lock = preload("res://Scripts/Mechanisms/RecordLockPuzzle.gd").new()
var escape: Node
var audio: Node

func configure(root_node: Node) -> void:
	main = root_node
	loop = main.get_node("LoopController")
	state = loop.state
	items = loop.items
	world = loop.world
	photo.mainline = self
	cabinet.mainline = self
	record_lock.mainline = self
	window = preload("res://Scenes/UI/PuzzleWindow.tscn").instantiate()
	window.name = "PuzzleWindow"
	main.add_child(window)
	window.configure(self)
	escape = preload("res://Scripts/Mechanisms/EscapeController.gd").new()
	escape.name = "EscapeController"
	add_child(escape)
	escape.configure(self)
	audio = preload("res://Scripts/Mechanisms/AlarmAudio.gd").new()
	add_child(audio)
	audio.configure(self)
	items.pickup_guard = pickup_error
	items.picked_up.connect(_picked_up)
	items.changed.connect(func(): refresh_pickups.call_deferred())
	world.room_changed.connect(install_room)
	loop.game_restored.connect(_restored)
	loop.loop_started.connect(func(_number): _restored())
	loop.interaction.item_use.register_handler(&"photo_frame", func(_context):
		var point := find_point(&"photo")
		return is_instance_valid(point) and interact(point))
	loop.interaction.item_use.register_handler(&"calendar", func(_context):
		var point := find_point(&"frame_clue")
		return is_instance_valid(point) and interact(point))
	install_room(world.current_room)
	update_goal()

func solved(id: StringName) -> bool:
	return bool(state.puzzle_flags.get(id, false))

func room_name(id: StringName) -> String:
	var names := {&"room_403": "403客房", &"room_401": "401客房", &"room_402": "402客房", &"room_405": "405客房", &"room_301": "301客房", &"staff_room": "员工室", &"cleaning_room": "清洁间", &"dining_room": "餐厅"}
	return names.get(id, str(id))

func remember(id: StringName, title: String, body: String) -> void:
	state.evidence_content[id] = {"title": title, "body": body}
	state.discover_evidence(id)
	loop.queue_autosave()

func update_goal() -> void:
	var body := "设置闹钟后，可将它经403墙洞送往405。猫眼可以观察走廊。离开后到402调查照片。"
	if solved(&"photo_402"):
		body = "原始登记纸移交至%s。调查那里的家具，再到员工室核对工具领用单。" % room_name(state.random_results.room_id)
	if solved(&"cabinet_staff"):
		body = "从工具柜取得撬棍。到2F阅读通道说明，核对照片与档案，再打开安全通道。"
	if solved(&"record_2f"):
		body = "记录锁已解除。双手持撬棍，在安全通道门前长按E开门。"
	if bool(state.world_flags.get("escaped", false)):
		body = "你已离开旅馆。"
	remember(&"mainline_goal", "本轮调查", body)
	items.changed.emit()

func _restored() -> void:
	update_goal()
	refresh_pickups()
	if bool(state.world_flags.get("escaped", false)):
		window.show_ending.call_deferred()

func _point(action: StringName, caption: String, x: float) -> Node:
	var point := PointScene.instantiate()
	point.name = "Mainline_" + str(action) + "_" + str(int(x))
	point.setup(self, action, caption, world.current_room.layout_point(action, Vector2(x, world.current_room.floor_y)))
	world.current_room.get_node("Contents").add_child(point)
	return point

func install_room(room: HotelRoom) -> void:
	if window != null:
		window.close_window()
	for child in room.get_node("Contents").get_children():
		if child.get_script() == Point:
			child.queue_free()
	var index := SEARCH_ROOMS.find(room.room_id)
	if index >= 0:
		for i in range(2):
			var candidate := index * 2 + i
			var point := _point(&"search", definition.search_labels[candidate], 100 + i * 170)
			point.position = room.layout_point(StringName("search" + str(i)), point.position)
			point.candidate_index = candidate
	match room.room_id:
		&"room_403":
			_point(&"hole", "墙洞 · 通往405", 760)
			_point(&"peek", "门上猫眼", 1490)
		&"room_405":
			_point(&"hole", "墙洞 · 通往403", 410)
		&"room_402":
			_point(&"frame_clue", "照片底框", 1000)
			_point(&"photo", "照片台", 1200)
		&"staff_room":
			_point(&"tool_rules", "工具领用单", 950)
			_point(&"cabinet", "工具柜", 1100)
		&"corridor_2":
			_point(&"exit_notice", "通道核对说明", 520)
			_point(&"record", "安全通道记录锁", 760)
			_point(&"exit", "安全通道大门", 1010)
	var guide := room.get_node_or_null("Contents/Guide")
	if guide != null:
		guide.hide()
	refresh_pickups()

func refresh_pickups() -> void:
	if not is_instance_valid(world.current_room):
		return
	for child in world.current_room.get_node("Contents").get_children():
		if not "instance_id" in child:
			continue
		if child.instance_id == definition.cabinet_item_id and items.instances.has(child.instance_id):
			# 原始柜内物品受锁控制；取走再丢下或关键回位后仍按已解状态显示。
			child.visible = solved(&"cabinet_staff")
		elif child.type_id in [&"photo_frame", &"calendar"]:
			child.hide()

func pickup_error(id: StringName) -> String:
	if id == definition.cabinet_item_id and not solved(&"cabinet_staff"):
		return "工具柜尚未打开"
	return ""

func _picked_up(id: StringName) -> void:
	if items.definition_for(id).type_id == &"alarm" and not state.world_flags.get("alarm_tutorial_seen", false):
		_open_first_alarm.call_deferred(id)

func _open_first_alarm(id: StringName) -> void:
	if loop.window.open_alarm(id):
		state.world_flags.alarm_tutorial_seen = true
		loop.queue_autosave()

func find_point(action: StringName) -> Node:
	for child in world.current_room.get_node("Contents").get_children():
		if child.get_script() == Point and child.action_id == action and not child.is_queued_for_deletion():
			return child
	return null

func can_submit(kind: String) -> bool:
	return window.mode == kind and not loop.busy and not world.transitioning and not loop.player.dead and is_instance_valid(window.target) and world.current_room.is_ancestor_of(window.target) and window.target.global_position.distance_to(loop.player.global_position) <= 100

func interact(point: Node) -> bool:
	if loop.busy or world.transitioning or get_tree().paused or loop.interaction.modal_open or not loop.player.control_enabled or not point.is_available(loop.player):
		return false
	match point.action_id:
		&"frame_clue":
			return loop.interaction.open_reading(point, "照片底框", "相纸顶部与两侧外缘留着白边。\n墙线、踢脚线和地毯花纹跨越碎片连续延伸。\n先收集三片照片，再到照片台拼合。", &"photo_frame_clue")
		&"tool_rules":
			return loop.interaction.open_reading(point, "工具领用单", "柜码由两项登记信息组成：\n入住日期的日（两位）＋BP呼叫编号末两位。\n不足两位时补0。请以原始登记纸为准。", &"tool_rules")
		&"exit_notice":
			return loop.interaction.open_reading(point, "安全通道核对说明", "依次核对：入住客房、循环起点、当前楼层。\n客房见住客照片，起点见归档记录，楼层见眼前标识。\n记录锁解除后，使用出口工具开门。", &"exit_notice")
		&"search":
			if point.candidate_index == int(state.random_results.candidate):
				var random: Dictionary = state.random_results
				return loop.interaction.open_reading(point, "原始登记纸", "入住日期：2000年12月%02d日\nBP呼叫编号末两位：%02d\n此纸为原始记录，请按领用单核对。" % [random.registration_day, random.bp_number], &"registry_note")
			return loop.interaction.open_reading(point, point.display_name, "你仔细检查了这里，没有找到登记纸。", &"")
		&"photo":
			return window.open_photo(point)
		&"cabinet":
			return window.open_cabinet(point)
		&"record":
			return window.open_record(point)
		&"hole":
			return window.open_hole(point)
		&"peek":
			return window.open_peek(point)
		&"exit":
			return escape.begin(point)
	return false

func transfer_item(id: StringName) -> String:
	if not can_submit("hole") or not items.instances.has(id) or items.instances[id].owner != &"inventory":
		return "请选择随身物品"
	var item: HotelItemDefinition = items.definition_for(id)
	if item.two_handed or item.record_only or item.evidence or not item.portable:
		return "墙洞只能通过小件物品"
	if item.type_id == &"alarm" and items.instances[id].get("alarm_phase", "idle") != "countdown":
		return "请先给闹钟设置延时，再放入墙洞"
	var destination: StringName = &"room_405" if world.current_room.room_id == &"room_403" else &"room_403"
	var record: Dictionary = items.instances[id]
	record.owner = &"world"
	record.room_id = destination
	var destination_scene: HotelRoom = load(world.room_scenes[destination]).instantiate()
	record.position = destination_scene.layout_point(&"hole", Vector2(65 if destination == &"room_405" else 1850, 520))
	record.position.x += 65 if destination == &"room_405" else -65
	destination_scene.free()
	items.inventory.remove(id)
	items.changed.emit()
	loop.queue_autosave()
	return ""
