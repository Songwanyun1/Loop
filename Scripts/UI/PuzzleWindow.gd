extends CanvasLayer

## 系统7图形窗口。模态谜题暂停；猫眼只锁输入，世界继续运行。
@export_group("可替换布局场景")
@export var photo_scene: PackedScene = preload("res://Scenes/UI/Views/PhotoView.tscn")
@export var cabinet_scene: PackedScene = preload("res://Scenes/UI/Views/CabinetView.tscn")
@export var record_scene: PackedScene = preload("res://Scenes/UI/Views/RecordView.tscn")
@export var hole_scene: PackedScene = preload("res://Scenes/UI/Views/HoleView.tscn")
@export var peek_scene: PackedScene = preload("res://Scenes/UI/Views/PeekView.tscn")
@export var ending_scene: PackedScene = preload("res://Scenes/UI/Views/EndingView.tscn")
@export var headings: Dictionary[StringName, String] = {
	&"photo": "402 · 住客照片", &"cabinet": "员工室 · 工具柜", &"record": "2F · 安全通道记录锁", &"peek": "猫眼 · 门外走廊", &"ending": "逃离"
}
var view: Control
var mainline: Node
var mode: String = ""
var target: Node
var content: VBoxContainer
var panel: PanelContainer
var screen: Control
var title: Label
var status: Label
var body: VBoxContainer
var selected_piece: int = -1
var selected_inverted: bool = false
var fragment_slots: Array = []
var sources: Array = []
var digits: Array[int] = [0, 0, 0, 0]
var digit_labels: Array[Label] = []
var digit_index: int = 0
var record_choices: Array[OptionButton] = []
var primary_button: Button
var _was_paused: bool
var _restore_control: bool
var peek_viewport: SubViewport
var peek_clock: Label

func configure(controller: Node) -> void:
	mainline = controller
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 18
	screen = %Screen
	panel = %Panel
	content = %Content
	title = %Title
	body = %Body
	status = %Status
	screen.hide()


func button(text: String, parent: Node, action: Callable) -> Button:
	var node := preload("res://Scenes/UI/Widgets/ListButton.tscn").instantiate() as Button
	node.text = text
	parent.add_child(node)
	node.pressed.connect(action)
	return node

func _open(kind: String, point: Node, pause_world: bool = true) -> bool:
	var loop = mainline.loop
	if not mode.is_empty() or loop.busy or mainline.world.transitioning or loop.bag.opened or loop.bag.dragging or loop.interaction.modal_open or loop.interaction.reading or get_tree().paused or not loop.player.control_enabled:
		return false
	if point != null and (not mainline.world.current_room.is_ancestor_of(point) or not point.is_available(loop.player)):
		return false
	_restore_control = loop.player.control_enabled
	_was_paused = get_tree().paused
	mainline.escape.cancel()
	loop.interaction.item_use.cancel()
	loop.player.set_control_enabled(false)
	loop.interaction.modal_open = true
	loop.interaction.refresh_targets()
	get_tree().paused = pause_world
	mode = kind
	AudioManager.play_cue(&"ui_open")
	target = point
	_clear_body()
	status.text = ""
	screen.show()
	return true

func _view(scene: PackedScene) -> Control:
	_clear_body()
	view = scene.instantiate()
	body.add_child(view)
	return view

func _bind_footer(callback: Callable) -> void:
	primary_button = view.get_node("%Confirm")
	primary_button.pressed.connect(callback)
	view.get_node("%Close").pressed.connect(close_window)
	primary_button.grab_focus()

func _clear_body() -> void:
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	primary_button = null


func close_window() -> void:
	if mode.is_empty():
		return
	if get_viewport().gui_is_dragging():
		get_viewport().gui_cancel_drag()
	AudioManager.play_cue(&"ui_close")
	mode = ""
	target = null
	screen.hide()
	if is_instance_valid(peek_viewport):
		peek_viewport.queue_free()
	peek_viewport = null
	get_tree().paused = _was_paused
	mainline.loop.interaction.modal_open = false
	mainline.loop.player.set_control_enabled(_restore_control)
	mainline.loop.interaction.refresh_targets()

func open_photo(point: Node) -> bool:
	if not _open("photo", point):
		return false
	selected_piece = -1
	title.text = headings.get(&"photo", "")
	_view(photo_scene)
	fragment_slots.clear()
	var positions: Array = mainline.photo.layout()
	for i in range(3):
		var tile = view.get_node("%Slot" + str(i))
		tile.setup(self, int(positions[i][0]), positions[i][1], i)
		tile.disabled = mainline.solved(&"photo_402")
		fragment_slots.append(tile)
	sources.clear()
	var variants := [[1, true], [2, false], [0, true], [1, false], [0, false], [2, true]]
	for i in range(variants.size()):
		var entry: Array = variants[i]
		var tile = view.get_node("%Source" + str(i))
		tile.setup(self, entry[0], entry[1])
		tile.disabled = mainline.photo.material(entry[0]).is_empty() or mainline.solved(&"photo_402")
		tile.tooltip_text = "尚未收集这片照片" if tile.disabled and not mainline.solved(&"photo_402") else "放入照片框"
		sources.append(tile)
	_bind_footer(submit_photo)
	if mainline.solved(&"photo_402"):
		status.text = "住客403 · 登记纸移交至%s" % mainline.room_name(mainline.state.random_results.room_id)
	else:
		status.text = "留意相纸白边、墙线和地毯的连续方向"
	return true

func select_fragment(piece: int, flipped: bool) -> void:
	selected_piece = piece
	selected_inverted = flipped
	for tile in sources:
		tile.queue_redraw()

func place_selected(slot: int) -> void:
	if mainline.photo.place(slot, selected_piece, selected_inverted):
		status.text = ""
		var positions: Array = mainline.photo.layout()
		for i in range(3):
			var tile = fragment_slots[i]
			tile.piece = int(positions[i][0])
			tile.inverted = positions[i][1]
			tile.texture = mainline.definition.photo_images[tile.piece] if tile.piece >= 0 else null
			tile.queue_redraw()

func submit_photo() -> void:
	var result: String = mainline.photo.submit()
	status.text = result if not result.is_empty() else "照片拼合成功 · 住客403 · 登记纸移交至%s" % mainline.room_name(mainline.state.random_results.room_id)
	AudioManager.play_cue(&"success" if result.is_empty() else &"error")
	if result.is_empty():
		for tile in fragment_slots + sources:
			tile.disabled = true
			tile.queue_redraw()

func open_cabinet(point: Node) -> bool:
	if not _open("cabinet", point): return false
	title.text = headings.get(&"cabinet", "")
	_view(cabinet_scene)
	var solved: bool = mainline.solved(&"cabinet_staff")
	view.get_node("%Solved").visible = solved
	view.get_node("%Wheels").visible = not solved
	view.get_node("%Instructions").visible = not solved
	view.get_node("%Confirm").visible = not solved
	digits.assign([0, 0, 0, 0])
	digit_index = 0
	digit_labels.clear()
	for i in range(4):
		view.get_node("%Plus" + str(i)).pressed.connect(change_digit.bind(i, 1))
		view.get_node("%Minus" + str(i)).pressed.connect(change_digit.bind(i, -1))
		digit_labels.append(view.get_node("%Value" + str(i)))
	_bind_footer(submit_cabinet)
	if solved: view.get_node("%Close").grab_focus()
	return true

func change_digit(index: int, amount: int) -> void:
	digits[index] = posmod(digits[index] + amount, 10)
	_update_digits()

func _update_digits() -> void:
	status.text = ""
	for i in range(digit_labels.size()):
		digit_labels[i].text = str(digits[i])
		digit_labels[i].modulate = Color("e6cb88") if i == digit_index else Color.WHITE

func submit_cabinet() -> void:
	var code := ""
	for digit in digits:
		code += str(digit)
	var result: String = mainline.cabinet.submit(code)
	status.text = result
	AudioManager.play_cue(&"success" if result.is_empty() else &"error")
	if result.is_empty():
		close_window()
		mainline.loop.hud.show_notice("工具柜已开启，取出撬棍；归档记录已记入J笔记")

func open_record(point: Node) -> bool:
	if not _open("record", point): return false
	title.text = headings.get(&"record", "")
	_view(record_scene)
	record_choices.clear()
	for i in range(3):
		var select: OptionButton = view.get_node("%Choice" + str(i))
		select.set_item_disabled(0, true)
		select.item_selected.connect(func(_index): status.text = "")
		record_choices.append(select)
	_bind_footer(submit_record)
	if mainline.solved(&"record_2f"): status.text = "记录锁已解除，使用撬棍打开通道"
	return true

func submit_record() -> void:
	var values: Array = []
	for select in record_choices:
		values.append(select.get_item_text(select.selected))
	var result: String = mainline.record_lock.submit(values)
	AudioManager.play_cue(&"success" if result.is_empty() else &"error")
	status.text = result if not result.is_empty() else "记录锁已解除，双手持撬棍，在门前长按E"

func open_hole(point: Node) -> bool:
	if not _open("hole", point):
		return false
	_build_hole()
	return true

func _build_hole() -> void:
	_view(hole_scene)
	var destination := "405" if mainline.world.current_room.room_id == &"room_403" else "403"
	title.text = "墙洞  →  " + destination
	var list: VBoxContainer = view.get_node("%Items")
	for id in mainline.items.inventory.slots:
		if id.is_empty() or mainline.items.definition_for(id).two_handed:
			continue
		var item: HotelItemDefinition = mainline.items.definition_for(id)
		var text := item.display_name
		if item.type_id == &"alarm":
			text += " · 已定时" if mainline.items.instances[id].get("alarm_phase", "idle") == "countdown" else " · 未定时"
		var send := button(text + "  →", list, send_item.bind(id))
		send.icon = preload("res://Scripts/UI/CraftingCard.gd").item_texture(item)
		send.expand_icon = true
		send.add_theme_constant_override("icon_max_width", 40)
	view.get_node("%Alarm").pressed.connect(_set_alarm)
	view.get_node("%Close").pressed.connect(close_window)
	view.get_node("%Close").grab_focus()

func send_item(id: StringName) -> void:
	var result: String = mainline.transfer_item(id)
	_build_hole()
	status.text = "物品已送达隔壁" if result.is_empty() else result

func _set_alarm() -> void:
	for id in mainline.items.inventory.slots:
		if not id.is_empty() and mainline.items.definition_for(id).type_id == &"alarm":
			close_window()
			mainline.loop.window.open_alarm(id)
			return
	status.text = "先拾取闹钟"

func open_peek(point: Node) -> bool:
	if not _open("peek", point, false):
		return false
	title.text = headings.get(&"peek", "")
	peek_viewport = SubViewport.new()
	peek_viewport.size = Vector2i(380, 380)
	peek_viewport.world_2d = World2D.new()
	peek_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(peek_viewport)
	var corridor: Node2D = load(mainline.world.room_scenes[&"corridor_4"]).instantiate()
	peek_viewport.add_child(corridor)
	corridor.apply_world_state(mainline.state)
	var camera := Camera2D.new()
	var door := corridor.get_node_or_null("Passages/To403")
	camera.position = Vector2(door.position.x + 75 if door != null else 1175, 345)
	peek_viewport.add_child(camera)
	_view(peek_scene)
	var image: TextureRect = view.get_node("%ViewportImage")
	image.texture = peek_viewport.get_texture()
	peek_clock = view.get_node("%Clock")
	view.get_node("%Close").pressed.connect(close_window)
	view.get_node("%Close").grab_focus()
	mainline.peek_opened.emit(peek_viewport, &"corridor_4")
	return true

func show_ending() -> void:
	if not bool(mainline.state.world_flags.get("escaped", false)): return
	close_window()
	if not _open("ending", null): return
	title.text = headings.get(&"ending", "")
	_view(ending_scene)
	AudioManager.stop_world_sounds()
	AudioManager.play_cue(&"ending")
	view.get_node("%LoopCount").text = "经历轮次：%d" % mainline.state.loop_number
	view.get_node("%Restart").pressed.connect(func():
		close_window()
		mainline.loop.window.open_menu()
		mainline.loop.window._confirm_new())
	view.get_node("%Quit").pressed.connect(mainline.loop.window.save_and_quit)
	view.get_node("%Restart").grab_focus()

func _process(_delta: float) -> void:
	if mode == "peek" and is_instance_valid(peek_clock):
		peek_clock.text = mainline.loop.clock.display_time()

func _input(event: InputEvent) -> void:
	if mode.is_empty() or not event is InputEventKey:
		return
	if not event.is_echo() and event.pressed:
		if event.is_action_pressed("ui_cancel") and mode != "ending":
			close_window()
		elif event.is_action_pressed("open_notes") and mode != "ending":
			close_window()
			mainline.loop.bag.open_inventory()
			mainline.loop.bag.show_page(2)
		elif event.is_action_pressed("ui_accept") and not get_viewport().gui_get_focus_owner() is OptionButton:
			match mode:
				"photo": submit_photo()
				"cabinet": submit_cabinet()
				"record": submit_record()
		elif mode == "cabinet" and digit_labels.size() == 4:
			var key: int = event.keycode if event.keycode != 0 else event.physical_keycode
			if key >= KEY_0 and key <= KEY_9:
				digits[digit_index] = key - KEY_0
				digit_index = (digit_index + 1) % 4
			elif key == KEY_BACKSPACE:
				digit_index = posmod(digit_index - 1, 4)
				digits[digit_index] = 0
			_update_digits()
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("open_notes") or (event.is_action_pressed("ui_accept") and not get_viewport().gui_get_focus_owner() is OptionButton) or (mode == "cabinet" and event.pressed and ((event.keycode >= KEY_0 and event.keycode <= KEY_9) or event.keycode == KEY_BACKSPACE)):
		get_viewport().set_input_as_handled()
