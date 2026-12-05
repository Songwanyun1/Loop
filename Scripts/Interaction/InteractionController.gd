extends Node

## 系统 3｜统一目标、E/R 输入与阅读模式。World 最终验证并执行通行。
var _using_hand_target: bool = false
var item_use: Node
var current_target: HotelInteractable
var candidates: Array[HotelInteractable] = []
var reading: bool = false
var modal_open: bool = false
var _was_paused: bool = false
var _world: Node
var _player: CharacterBody2D
var _hud: CanvasLayer
var _window: CanvasLayer
var _restore_control: bool = false


func configure(world: Node, player: CharacterBody2D, hud: CanvasLayer) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_world = world
	_player = player
	_hud = hud
	_window = hud.get_node("ReadingWindow")
	_window.process_mode = Node.PROCESS_MODE_ALWAYS
	_window.closed.connect(close_reading)
	_world.room_changed.connect(_on_room_changed)


func _physics_process(_delta: float) -> void:
	if not get_tree().paused:
		refresh_targets()


func refresh_targets() -> void:
	candidates.clear()
	if _world == null:
		return
	if not reading and not modal_open and not get_tree().paused and not _world.transitioning and _player.control_enabled and is_instance_valid(_world.current_room):
		_collect(_world.current_room)
		candidates.sort_custom(_nearer)
	if not is_instance_valid(current_target) or not candidates.has(current_target):
		_select(candidates[0] if not candidates.is_empty() else null)
	if item_use != null and not item_use.active_id.is_empty():
		return
	var prompt := current_target.get_prompt() if is_instance_valid(current_target) else ""
	var hand_id: StringName = item_use.items.inventory.selected_hand_item() if item_use != null else &""
	var can_use_hand: bool = not _player.is_hiding and not hand_id.is_empty() and not reading and not modal_open and not get_tree().paused and not _world.transitioning and _player.control_enabled
	if not can_use_hand:
		_using_hand_target = false
	if can_use_hand and (_using_hand_target or not is_instance_valid(current_target)):
		prompt = "E 使用 · " + item_use.items.definition_for(hand_id).display_name
	if can_use_hand and not candidates.is_empty():
		prompt += "   ·   R 切换场景 / 手持物品"
	if candidates.size() > 1:
		prompt += "   ·   R 切换目标 (%d/%d)" % [candidates.find(current_target) + 1, candidates.size()]
	_hud.show_interaction_prompt(prompt)


func _collect(node: Node) -> void:
	for child in node.get_children():
		if child is HotelInteractable and child.is_available(_player):
			if not _player.is_hiding:
				candidates.append(child)
		_collect(child)


func _nearer(a: HotelInteractable, b: HotelInteractable) -> bool:
	var da := a.global_position.distance_squared_to(_player.global_position)
	var db := b.global_position.distance_squared_to(_player.global_position)
	return str(a.get_path()) < str(b.get_path()) if is_equal_approx(da, db) else da < db


func _select(target: HotelInteractable) -> void:
	_using_hand_target = false
	if is_instance_valid(current_target):
		current_target.set_selected(false)
	current_target = target
	if is_instance_valid(current_target):
		current_target.set_selected(true)


func _input(event: InputEvent) -> void:
	if reading:
		if event.is_action_pressed("ui_cancel") and not event.is_echo():
			close_reading()
		if event is InputEventKey:
			get_viewport().set_input_as_handled()


func _unhandled_key_input(event: InputEvent) -> void:
	if get_tree().paused or modal_open:
		return
	if event.is_action_released("use_passage"):
		if item_use != null:
			item_use.release()
		return
	if event.is_echo() or not (event.is_action_pressed("use_passage") or event.is_action_pressed("cycle_interaction")):
		return
	refresh_targets()
	if event.is_action_pressed("cycle_interaction") and item_use != null and not item_use.items.inventory.selected_hand_item().is_empty() and not candidates.is_empty():
		if _using_hand_target:
			_using_hand_target = false
			_select(candidates[0])
		elif candidates.find(current_target) == candidates.size() - 1:
			_using_hand_target = true
			if is_instance_valid(current_target):
				current_target.set_selected(false)
		else:
			_select(candidates[candidates.find(current_target) + 1])
		refresh_targets()
	elif event.is_action_pressed("cycle_interaction") and candidates.size() > 1:
		_select(candidates[(candidates.find(current_target) + 1) % candidates.size()])
		refresh_targets()
	elif event.is_action_pressed("use_passage"):
		if is_instance_valid(current_target) and not _using_hand_target:
			try_interact(current_target)
		elif item_use != null:
			item_use.begin_selected()
	get_viewport().set_input_as_handled()


func try_interact(target: HotelInteractable) -> bool:
	refresh_targets()
	if reading or modal_open or get_tree().paused or not is_instance_valid(target) or not candidates.has(target):
		return false
	var result := target.interact(self)
	refresh_targets()
	return result


func request_travel(passage: HotelPassage) -> bool:
	return false if reading else _world.request_travel(passage)


func open_reading(target: HotelInteractable, title: String, body: String, evidence_id: StringName) -> bool:
	if reading or modal_open or get_tree().paused or not candidates.has(target) or not target.is_available(_player) or _world.transitioning or not _player.control_enabled:
		return false
	if item_use != null:
		item_use.cancel()
	reading = true
	_restore_control = _player.control_enabled
	_was_paused = get_tree().paused
	_player.set_control_enabled(false)
	get_tree().paused = true
	_window.show_content(title, body)
	var state := get_node("/root/GameState")
	if not evidence_id.is_empty():
		state.evidence_content[evidence_id] = {"title": title, "body": body}
	state.discover_evidence(evidence_id)
	_hud.clear_notice()
	refresh_targets()
	return true


func close_reading() -> void:
	if not reading:
		return
	reading = false
	_window.hide()
	get_tree().paused = _was_paused
	_player.set_control_enabled(_restore_control)
	refresh_targets()


func _on_room_changed(_room: HotelRoom) -> void:
	_select(null)
	candidates.clear()
	_hud.show_interaction_prompt("")


func _exit_tree() -> void:
	if reading:
		get_tree().paused = _was_paused
