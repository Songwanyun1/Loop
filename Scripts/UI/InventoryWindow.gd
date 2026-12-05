extends CanvasLayer

## 三分页详情与常驻四格。界面提交请求，Items 保留物品判定。
var opened: bool = false
var items: Node
var interaction: Node
var selected_id: StringName
var selected_card: StringName
var selected_note: StringName
var page: int = 0
var slots: Array[Button] = []
var quick_slots: Array[Button] = []
var tabs: Array[Button] = []
var drop_surface: Control
var overlay: Panel
var quickbar: HBoxContainer
var details: RichTextLabel
var detail_title: Label
var preview: TextureRect
var notice: Label
var records: VBoxContainer
var notes: VBoxContainer
var note_body: RichTextLabel
var note_title: Label
var paper: Panel
var item_list: VBoxContainer
var card_scroll: ScrollContainer
var note_scroll: ScrollContainer
var detail_panel: Control
var close_button: Button
var dragging: bool = false
var _drag_restore: bool
var _restore_control: bool
var _was_paused: bool
var _notice_timer: float = 0.0

func configure(controller: Node, interaction_controller: Node) -> void:
	items = controller
	interaction = interaction_controller
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	_build()
	items.changed.connect(refresh)
	items.state.evidence_discovered.connect(func(_id): refresh())
	refresh()


func _button(text: String, callback: Callable) -> Button:
	var button := preload("res://Scenes/UI/Widgets/ListButton.tscn").instantiate() as Button
	button.text = text
	button.pressed.connect(callback)
	return button

func _build() -> void:
	drop_surface = %DropSurface
	overlay = %Overlay
	quickbar = %Quickbar
	details = %Details
	detail_title = %DetailTitle
	preview = %Preview
	notice = %Notice
	records = %Records
	notes = %Notes
	note_body = %NoteBody
	note_title = %NoteTitle
	paper = %Paper
	item_list = %ItemList
	card_scroll = %CardScroll
	note_scroll = %NoteScroll
	detail_panel = %DetailPanel
	close_button = %CloseButton
	drop_surface.window = self
	for i in range(4):
		var slot = get_node("%Slots" + str(i))
		var quick = get_node("%QuickSlots" + str(i))
		for pair in [[slot, false], [quick, true]]:
			pair[0].window = self
			pair[0].index = i
			pair[0].compact = pair[1]
			pair[0].pressed.connect(select_slot.bind(i))
		slots.append(slot)
		quick_slots.append(quick)
	for i in range(3):
		var tab = get_node("%Tabs" + str(i))
		tabs.append(tab)
		tab.pressed.connect(show_page.bind(i))
	close_button.pressed.connect(close_inventory)
	overlay.hide()


func can_manage() -> bool:
	return items != null and not interaction.reading and not items.world.transitioning and (opened or dragging or (not get_tree().paused and items.player.control_enabled))

func begin_drag() -> void:
	dragging = true
	drop_surface.mouse_filter = Control.MOUSE_FILTER_STOP
	_drag_restore = items.player.control_enabled
	items.player.set_control_enabled(false)
	interaction.refresh_targets()

func end_drag() -> void:
	if not dragging:
		return
	dragging = false
	drop_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not opened:
		items.player.set_control_enabled(_drag_restore)
	interaction.refresh_targets()

func _input(event: InputEvent) -> void:
	if items == null:
		return
	if interaction.modal_open and not opened:
		return
	if dragging and event is InputEventKey:
		if event.is_action_pressed("ui_cancel") and not event.is_echo():
			get_viewport().gui_cancel_drag()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("open_notes") and not event.is_echo():
		if opened or open_inventory():
			show_page(2)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("inventory") and not event.is_echo():
		if opened:
			close_inventory()
		else:
			open_inventory()
		get_viewport().set_input_as_handled()
		return
	if opened and event is InputEventKey:
		if not event.is_echo():
			if event.is_action_pressed("ui_cancel"):
				close_inventory()
			elif event.is_action_pressed("toggle_flashlight"):
				items.toggle_flashlight()
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if _notice_timer > 0:
		_notice_timer -= delta
		if _notice_timer <= 0:
			notice.text = ""

func _notify(text: String) -> void:
	notice.text = text
	_notice_timer = 3.0

func open_inventory() -> bool:
	if opened or dragging or not can_manage():
		return false
	if interaction.item_use != null:
		interaction.item_use.cancel()
	_restore_control = items.player.control_enabled
	_was_paused = get_tree().paused
	opened = true
	items.player.set_control_enabled(false)
	interaction.refresh_targets()
	get_tree().paused = true
	overlay.show()
	notice.text = ""
	refresh()
	close_button.grab_focus()
	AudioManager.play_cue(&"ui_open")
	return true

func close_inventory() -> void:
	if not opened:
		return
	if get_viewport().gui_is_dragging():
		get_viewport().gui_cancel_drag()
	opened = false
	overlay.hide()
	AudioManager.play_cue(&"ui_close")
	get_tree().paused = _was_paused
	items.player.set_control_enabled(_restore_control)
	interaction.refresh_targets()

func show_page(index: int) -> void:
	page = index
	refresh()

func select_slot(index: int) -> void:
	selected_id = items.inventory.slots[index]
	items.inventory.select_for_use(selected_id)
	refresh()

func request_move(source: int, target: int, id: StringName) -> bool:
	if not can_manage() or source not in range(4) or items.inventory.slots[source] != id:
		return false
	var error: String = items.inventory.move_error(source, target)
	if not error.is_empty():
		_notify(error)
		return false
	items.move_item(source, target)
	selected_id = id
	items.inventory.select_for_use(id)
	refresh()
	return true

func request_drop(source: int, id: StringName) -> bool:
	if opened or not can_manage() or source not in range(4) or items.inventory.slots[source] != id:
		return false
	if not items.drop_item(id):
		return false
	selected_id = &""
	_notify("已丢弃")
	refresh()
	return true

func refresh() -> void:
	if items == null or slots.is_empty():
		return
	if items.inventory.find_slot(selected_id) < 0:
		selected_id = &""
		for id in items.inventory.slots:
			if not id.is_empty():
				selected_id = id
				break
	item_list.visible = page == 0
	card_scroll.visible = page == 1
	note_scroll.visible = page == 2
	detail_panel.visible = page != 2
	paper.visible = page == 2
	for index in range(3):
		tabs[index].theme_type_variation = "SelectedButton" if index == page else ""
	for index in range(4):
		var id: StringName = items.inventory.slots[index]
		var name_text: String = "空" if id.is_empty() else items.definition_for(id).display_name
		if index == 2 and items.player.injury_level >= 2:
			name_text = "重伤禁用"
		if not id.is_empty() and items.definition_for(id).two_handed:
			name_text += " ↔"
		var chosen := not id.is_empty() and id == selected_id
		slots[index].icon = items.definition_for(id).icon_texture if not id.is_empty() else null
		quick_slots[index].icon = slots[index].icon
		slots[index].text = items.inventory.SLOT_NAMES[index] + "  " + name_text
		slots[index].theme_type_variation = "SelectedButton" if chosen else ""
		quick_slots[index].text = items.inventory.SLOT_NAMES[index] + "\n" + name_text
		quick_slots[index].theme_type_variation = "SelectedButton" if chosen else ""
	_rebuild_records()
	_update_detail()

func _rebuild_records() -> void:
	if not items.has_record(selected_card):
		selected_card = &""
	if not items.state.has_evidence(selected_note):
		selected_note = &""
	for list in [records, notes]:
		for child in list.get_children():
			list.remove_child(child)
			child.queue_free()
	for id in items.state.item_records:
		var button := _button(str(items.state.item_records[id]), show_card.bind(id))
		button.custom_minimum_size.y = 64
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		records.add_child(button)
		if id == selected_card:
			button.theme_type_variation = "SelectedButton"
		if selected_card.is_empty():
			selected_card = id
	for id in items.state.get_discovered_evidence():
		if not items.state.evidence_content.has(id):
			continue
		var button := _button(str(items.state.evidence_content[id].title).get_slice("（", 0), show_note.bind(id))
		button.custom_minimum_size.y = 64
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		notes.add_child(button)
		if id == selected_note:
			button.theme_type_variation = "SelectedButton"
		if selected_note.is_empty():
			selected_note = id

func _update_detail() -> void:
	preview.texture = null
	details.text = ""
	if page == 0:
		if items.inventory.find_slot(selected_id) < 0:
			for id in items.inventory.slots:
				if not id.is_empty():
					selected_id = id
					break
		var definition: HotelItemDefinition = items.definition_for(selected_id) if items.inventory.find_slot(selected_id) >= 0 else null
		detail_title.text = "尚未携带物品" if definition == null else definition.display_name
		if definition != null:
			preview.texture = definition.preview_texture
			details.text = definition.description
			if definition.max_uses > 0:
				details.text += "\n剩余次数：%d" % items.instances[selected_id].uses_left
	elif page == 1:
		var definition: HotelItemDefinition = items.catalog.get_definition(selected_card) if items.has_record(selected_card) else null
		detail_title.text = "尚未获得房卡" if definition == null else definition.display_name
		if definition != null:
			preview.texture = definition.preview_texture
			details.text = definition.description
	else:
		if items.state.evidence_content.has(selected_note):
			var entry: Dictionary = items.state.evidence_content[selected_note]
			note_title.text = entry.title
			note_body.text = entry.body
		else:
			note_title.text = "尚无笔记"
			note_body.text = ""

func show_card(id: StringName) -> void:
	selected_card = id
	refresh()

func show_note(id: StringName) -> void:
	selected_note = id
	refresh()
	note_body.scroll_to_line(0)

func _exit_tree() -> void:
	if opened:
		get_tree().paused = _was_paused
