extends CanvasLayer

## 系统8功能界面。只提交请求，所有物品转移仍由Loop/Items判定。
@export_group("可替换界面场景")
@export var menu_scene: PackedScene = preload("res://Scenes/UI/Views/MenuView.tscn")
@export var settings_scene: PackedScene = preload("res://Scenes/UI/Views/SettingsView.tscn")
@export var controls_scene: PackedScene = preload("res://Scenes/UI/Views/ControlsView.tscn")
@export var confirm_scene: PackedScene = preload("res://Scenes/UI/Views/NewGameView.tscn")
@export var alarm_scene: PackedScene = preload("res://Scenes/UI/Views/AlarmView.tscn")
@export var corpse_scene: PackedScene = preload("res://Scenes/UI/CorpseWindow.tscn")
@export var game_title: String = "LOOP：4楼"
@export var show_control_hint: bool = true
var view: Control
var subpage: String = ""
var loop: Node
var mode: String = ""
var panel: PanelContainer
var content: VBoxContainer
var status: Label
var shade: ColorRect
var alarm_value: SpinBox
var alarm_id: StringName
var self_slot: int = 0
var corpse_slot: int = 0
var _restore_control: bool = true
var _was_paused: bool = false
var _startup: bool = false
var _message: String = ""
var corpse_view: Control

func configure(controller: Node) -> void:
	loop = controller
	layer = 16
	process_mode = Node.PROCESS_MODE_ALWAYS
	status = %Status
	shade = %Shade
	panel = %Panel
	content = %Content
	panel.hide()
	shade.hide()

func _process(_delta: float) -> void:
	if loop == null:
		return
	status.visible = mode.is_empty() and not loop.bag.opened and not loop.interaction.reading and not loop.interaction.modal_open
	var alarm_text := ""
	for record in loop.items.instances.values():
		if record.type_id == &"alarm" and record.get("alarm_phase", "idle") != "idle":
			alarm_text = "\n闹钟%s · %.1f秒" % ["倒计时" if record.alarm_phase == "countdown" else "响铃", record.alarm_left]
	var controls := "Tab 背包 · J 笔记 · C 合成 · Esc 菜单"
	if not show_control_hint: controls = ""
	status.text = "第%d轮 · %s   主观时间 %s\n实体闹钟 %s%s\n%s" % [loop.state.loop_number, ["完好", "轻伤", "重伤"][loop.player.injury_level], loop.clock.display_time(), loop.clock.display_time(true), alarm_text, controls]


func _clear() -> void:
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()

func _open(kind: String) -> bool:
	if not mode.is_empty() or loop.busy or loop.world.transitioning or loop.interaction.reading or loop.interaction.modal_open or loop.bag.opened or loop.bag.dragging or get_tree().paused or not loop.player.control_enabled:
		return false
	_restore_control = loop.player.control_enabled
	_was_paused = get_tree().paused
	loop.interaction.item_use.cancel()
	loop.player.set_control_enabled(false)
	loop.interaction.modal_open = true
	loop.interaction.refresh_targets()
	get_tree().paused = true
	mode = kind
	AudioManager.play_cue(&"ui_open")
	shade.show()
	panel.show()
	return true

func close_window(force: bool = false) -> void:
	if mode.is_empty():
		return
	if subpage == "settings" and not AudioManager.save_settings() and not force:
		view.get_node("%Hint").text = AudioManager.last_error
		return
	subpage = ""
	AudioManager.play_cue(&"ui_close")
	mode = ""
	_startup = false
	panel.hide()
	shade.hide()
	loop.interaction.modal_open = false
	get_tree().paused = _was_paused
	loop.player.set_control_enabled(_restore_control)
	loop.interaction.refresh_targets()

func open_menu(startup: bool = false) -> bool:
	if not _open("menu"):
		return false
	_startup = startup
	_message = ""
	_build_menu()
	return true

func _set_view(scene: PackedScene) -> Control:
	_clear()
	view = scene.instantiate()
	content.add_child(view)
	return view

func _build_menu() -> void:
	subpage = ""
	var page := _set_view(menu_scene)
	if _startup: page.get_node("%Heading").text = game_title
	page.get_node("%Message").text = _message
	page.get_node("%Resume").visible = not _startup
	page.get_node("%Save").visible = not _startup and not loop.preview_mode
	page.get_node("%Continue").visible = not loop.preview_mode
	page.get_node("%NewGame").visible = not loop.preview_mode
	page.get_node("%Continue").text = "继续存档" if _startup else "读取存档"
	page.get_node("%Continue").disabled = not (FileAccess.file_exists(loop.saves.path) or FileAccess.file_exists(loop.saves.path + ".bak"))
	page.get_node("%Quit").text = "退出游戏" if _startup else "保存并退出"
	if loop.preview_mode: page.get_node("%Quit").text = "退出试玩"
	page.get_node("%Resume").pressed.connect(close_window)
	page.get_node("%Save").pressed.connect(func():
		_message = "已保存" if loop.save_now() else "保存失败：" + loop.saves.last_error
		_build_menu())
	page.get_node("%Continue").pressed.connect(func():
		if not loop.load_game():
			_message = loop.saves.last_error
			_build_menu())
	page.get_node("%NewGame").pressed.connect(_confirm_new)
	page.get_node("%Settings").pressed.connect(open_settings)
	page.get_node("%Controls").pressed.connect(open_controls)
	page.get_node("%Quit").pressed.connect(save_and_quit)
	var focus: Button = page.get_node("%Continue") if _startup else page.get_node("%Resume")
	if focus.disabled: focus = page.get_node("%NewGame")
	focus.grab_focus()

func open_settings() -> void:
	if mode != "menu": return
	subpage = "settings"
	var page := _set_view(settings_scene)
	for pair in [["Master", &"master"], ["Ambience", &"ambience"], ["Sfx", &"sfx"]]:
		var slider: HSlider = page.get_node("%" + pair[0])
		var value_label: Label = page.get_node("%" + pair[0] + "Value")
		slider.value = AudioManager.volumes[pair[1]] * 100
		value_label.text = "%d%%" % slider.value
		slider.value_changed.connect(func(value):
			AudioManager.set_volume(pair[1], value / 100.0)
			value_label.text = "%d%%" % value)
	page.get_node("%Reset").pressed.connect(func():
		AudioManager.set_volume(&"master", 0.8)
		AudioManager.set_volume(&"ambience", 0.6)
		AudioManager.set_volume(&"sfx", 0.8)
		open_settings())
	page.get_node("%Back").pressed.connect(_back_to_menu)
	page.get_node("%Master").grab_focus()

func _back_to_menu() -> void:
	if subpage == "settings" and not AudioManager.save_settings():
		view.get_node("%Hint").text = AudioManager.last_error
		return
	_build_menu()

func open_controls() -> void:
	if mode != "menu": return
	subpage = "controls"
	var page := _set_view(controls_scene)
	page.get_node("%Back").pressed.connect(_back_to_menu)
	page.get_node("%Back").grab_focus()

func _confirm_new() -> void:
	subpage = "confirm_new"
	var page := _set_view(confirm_scene)
	page.get_node("%Confirm").pressed.connect(func(): loop.new_game())
	page.get_node("%Back").pressed.connect(_build_menu)
	page.get_node("%Back").grab_focus()

func save_and_quit() -> void:
	if subpage == "settings" and not AudioManager.save_settings():
		view.get_node("%Hint").text = AudioManager.last_error
		return
	if loop.preview_mode:
		get_tree().quit()
		return
	# 还没选择继续/新局时，绝不能用临时初始状态覆盖现有存档。
	if _startup:
		get_tree().quit()
		return
	if loop.save_now():
		get_tree().quit()
	else:
		_message = "保存失败，仍留在游戏中：" + loop.saves.last_error
		if mode == "menu":
			_build_menu()

func open_alarm(id: StringName) -> bool:
	if not loop.items.instances.has(id) or loop.items.definition_for(id).type_id != &"alarm" or loop.items.instances[id].owner != &"inventory" or not _open("alarm"):
		return false
	alarm_id = id
	var page := _set_view(alarm_scene)
	alarm_value = page.get_node("%Value")
	var dial: Control = page.get_node("%Dial")
	alarm_value.value = float(loop.items.instances[id].get("alarm_delay", 8))
	dial.seconds = alarm_value.value
	alarm_value.value_changed.connect(func(value): dial.seconds = value; dial.queue_redraw())
	for preset in page.get_node("%Presets").get_children():
		preset.pressed.connect(func(): alarm_value.value = float(preset.get_meta("seconds", 8)))
	page.get_node("%Confirm").pressed.connect(confirm_alarm)
	page.get_node("%Cancel").pressed.connect(close_window)
	alarm_value.get_line_edit().grab_focus()
	return true

func confirm_alarm() -> void:
	if mode != "alarm":
		return
	alarm_value.apply()
	if loop.clock.arm(alarm_id, alarm_value.value):
		close_window()
		loop.queue_autosave()

func open_corpse() -> bool:
	if not loop.can_touch_corpse() or not _open("corpse"):
		return false
	self_slot = 0
	corpse_slot = 0
	_message = ""
	_build_corpse()
	return true

func _build_corpse() -> void:
	_clear()
	corpse_view = corpse_scene.instantiate()
	corpse_view.window = self
	corpse_view.loop = loop
	content.add_child(corpse_view)

func move_dragged_item(data: Dictionary, side: int, index: int, record_target: bool) -> void:
	var success: bool = loop.move_corpse_drag(data, side, index, record_target)
	_message = "" if success else "位置不兼容，物品未移动。"
	if is_instance_valid(corpse_view):
		corpse_view.refresh(_message)

func _input(event: InputEvent) -> void:
	if mode.is_empty() or not event is InputEventKey or event.is_echo(): return
	if event.is_action_pressed("ui_cancel"):
		if mode == "menu" and not subpage.is_empty():
			_back_to_menu()
		elif not _startup:
			close_window()
		get_viewport().set_input_as_handled()
	elif mode == "alarm" and event.is_action_pressed("ui_accept"):
		confirm_alarm()
		get_viewport().set_input_as_handled()

func _unhandled_key_input(event: InputEvent) -> void:
	if mode.is_empty() and event.is_action_pressed("ui_cancel") and not event.is_echo():
		if open_menu():
			get_viewport().set_input_as_handled()
