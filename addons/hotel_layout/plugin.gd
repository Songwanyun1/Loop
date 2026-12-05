@tool
extends EditorPlugin

const Validator = preload("res://addons/hotel_layout/LayoutValidator.gd")
var dock: VBoxContainer
var rooms: OptionButton
var status: RichTextLabel
var catalog: HotelRoomCatalog

func _enter_tree() -> void:
	catalog = load("res://Data/World/Rooms.tres")
	dock = VBoxContainer.new()
	dock.name = "旅馆布局"
	dock.custom_minimum_size.x = 260
	var title := Label.new()
	title.text = "实际房间场景 / 可撤销编辑"
	dock.add_child(title)
	rooms = OptionButton.new()
	dock.add_child(rooms)
	for id in catalog.rooms:
		rooms.add_item(str(id))
	_button("打开所选房间", _open)
	_button("校验当前房间", _validate)
	_button("同步选中家具的关联点（可撤销）", _sync)
	_button("保存并试玩当前房间", _play)
	_button("打开UI主题", func(): EditorInterface.edit_resource(load("res://Data/UI/HotelTheme.tres")))
	_button("打开音频资源", func(): EditorInterface.edit_resource(load("res://Data/Audio/Default.tres")))
	_button("打开房间目录", func(): EditorInterface.edit_resource(catalog))
	status = RichTextLabel.new()
	status.custom_minimum_size = Vector2(240, 200)
	status.fit_content = true
	status.text = "使用Godot的移动、网格吸附和撤销。\n家具可填Texture与Linked Nodes；同步按钮将关联物品/标记的X对齐。\n试玩关闭存档与怪物，使用独立进程。"
	dock.add_child(status)
	add_control_to_dock(DOCK_SLOT_RIGHT_UL, dock)

func _button(text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	dock.add_child(button)

func _exit_tree() -> void:
	remove_control_from_docks(dock)
	dock.queue_free()

func _open() -> void:
	var id: StringName = catalog.rooms.keys()[rooms.selected]
	EditorInterface.open_scene_from_path(catalog.rooms[id].resource_path)

func _validate() -> bool:
	var room := EditorInterface.get_edited_scene_root()
	var errors := Validator.validate_room(room, catalog)
	status.text = "校验通过。仍需试玩确认通行与交互距离。" if errors.is_empty() else "\n".join(errors)
	return errors.is_empty()

func _sync() -> void:
	var changes: Array = []
	for node in EditorInterface.get_selection().get_selected_nodes():
		if not node is Node2D or not "linked_nodes" in node: continue
		for path in node.linked_nodes:
			var linked := node.get_node_or_null(path) as Node2D
			if linked == null: continue
			var next := linked.position
			next.x = linked.get_parent().to_local(node.global_position).x
			changes.append([linked, linked.position, next])
	if changes.is_empty():
		status.text = "选择家具，在检查器Linked Nodes里指定关联物品或LayoutPoints标记。"
		return
	var undo := get_undo_redo()
	undo.create_action("同步家具关联点")
	for change in changes:
		undo.add_do_property(change[0], "position", change[2])
		undo.add_undo_property(change[0], "position", change[1])
	undo.commit_action()
	status.text = "已同步%d个关联点，可Ctrl+Z撤销。" % changes.size()

func _play() -> void:
	if not _validate(): return
	var room := EditorInterface.get_edited_scene_root()
	EditorInterface.save_all_scenes()
	var pid := OS.create_process(OS.get_executable_path(), ["--path", ProjectSettings.globalize_path("res://"), "--", "--preview-room=" + str(room.room_id)])
	status.text = "已启动独立试玩：不读写正式存档，怪物关闭。" if pid > 0 else "试玩进程启动失败。"
