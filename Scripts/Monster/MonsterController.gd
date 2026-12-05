extends Node

## 系统6唯一怪物逻辑：非当前房间持续模拟，表现节点仅为视图。
signal state_changed(mode: String)
signal respawned(room_id: StringName)
signal attack_started(fatal: bool)
signal repelled(type_id: StringName)
const ActorScene = preload("res://Scenes/Monster/Monster.tscn")
const Wardrobe = preload("res://Scripts/Monster/Wardrobe.gd")
const HIDE_ROOMS = [&"room_403", &"room_402", &"room_401", &"room_405", &"room_301"]
@export var definition: HotelMonsterDefinition = preload("res://Data/Monster/Default.tres")
var loop: Node
var player: CharacterBody2D
var items: Node
var world: Node
var light: Node
var navigation = preload("res://Scripts/Monster/MonsterNavigation.gd").new()
var actor: CharacterBody2D
var feedback: CanvasLayer
var peek_actor: CharacterBody2D
var peek_room: String
var _step_elapsed: float = 0
var _door_grace: float = 0
var _hidden_point: Node
var _closet_transition: float = 0
var _seen_hiding: bool = false
var _grab_restore_control: bool = true
var _last_player_room: String
var _projectile_hits: Dictionary = {}
var _last_noise: String = ""
var _last_noise_time: float = -100
var _animation_time: float = 0
var record: Dictionary:
	get: return loop.state.world_flags.get("monster", {})

func configure(main: Node) -> void:
	loop = main.get_node("LoopController")
	player = loop.player
	items = loop.items
	world = loop.world
	light = main.get_node("FlashlightController")
	navigation.configure(world, loop.state)
	actor = ActorScene.instantiate()
	actor.name = "MonsterActor"
	main.add_child(actor)
	feedback = preload("res://Scripts/UI/MonsterFeedback.gd").new()
	main.add_child(feedback)
	feedback.configure(self)
	var audio := preload("res://Scripts/Monster/MonsterAudio.gd").new()
	add_child(audio)
	audio.configure(self)
	player.footstep.connect(_footstep)
	items.noise_emitted.connect(hear_noise)
	loop.interaction.item_use.effect_requested.connect(_on_item_effect)
	world.room_changed.connect(_room_changed)
	loop.death_started.connect(_death_started)
	loop.loop_started.connect(func(_number): reset_for_loop())
	loop.game_restored.connect(restore_state)
	loop.before_snapshot.connect(_before_snapshot)
	var mainline := main.get_node_or_null("MainlineController")
	if mainline != null: mainline.peek_opened.connect(_peek_opened)
	_last_player_room = str(world.current_room.room_id)
	if record.is_empty(): reset_for_loop()
	else: restore_state()
	_install_wardrobe()

func reset_for_loop() -> void:
	exit_wardrobe(false)
	loop.state.world_flags.erase("hiding")
	var door_x: float = 1100.0
	for edge in navigation.edges["corridor_4"]:
		if edge.to == "room_403": door_x = edge.x
	loop.state.world_flags.monster = {"room": "corridor_4", "x": door_x + 40, "facing": -1, "mode": "patrol", "goal_room": "corridor_4", "goal_x": door_x + 300, "timer": 0.0, "grace": definition.spawn_grace, "lost": 0.0, "search_left": definition.room_search_seconds, "patrol_leg": 0, "fatal": false}
	_closet_transition = 0
	_seen_hiding = false
	_projectile_hits.clear()
	_door_grace = definition.door_safety_seconds
	_restore_actor()

func restore_state() -> void:
	_closet_transition = 0
	_seen_hiding = false
	_projectile_hits.clear()
	if record.is_empty():
		reset_for_loop()
		return
	_install_wardrobe()
	var hiding: Dictionary = loop.state.world_flags.get("hiding", {})
	if not hiding.is_empty() and hiding.get("room") == str(world.current_room.room_id) and record.mode != "grab":
		player.is_hiding = true
		player.visual.hide()
	else:
		player.is_hiding = false
		player.visual.show()
	if record.mode == "grab":
		_grab_restore_control = true
		_lock_grab()
	_restore_actor()

func _before_snapshot() -> void:
	# 即使在抓取演出中退出，timer和fatal也保存在monster记录，读档继续而非重复扣伤。
	if player.is_hiding:
		loop.state.world_flags.hiding = {"room": str(world.current_room.room_id), "x": player.position.x}
	else:
		loop.state.world_flags.erase("hiding")

func _room_changed(_room: HotelRoom) -> void:
	var old := _last_player_room
	_last_player_room = str(world.current_room.room_id)
	var saved_hiding: Dictionary = loop.state.world_flags.get("hiding", {}).duplicate(true) if loop.busy else {}
	exit_wardrobe(false)
	if not saved_hiding.is_empty(): loop.state.world_flags.hiding = saved_hiding
	_install_wardrobe()
	_door_grace = definition.door_safety_seconds
	if not loop.busy and not record.is_empty() and record.mode in ["chase", "windup"] and record.goal_room == old:
		record.mode = "chase"
		record.goal_room = _last_player_room
		record.goal_x = player.position.x
		record.lost = 0.0
	_restore_actor()

func _install_wardrobe() -> void:
	_hidden_point = null
	if world.current_room.room_id not in HIDE_ROOMS: return
	for child in world.current_room.get_node("Contents").get_children():
		if child.get_script() == Wardrobe:
			_hidden_point = child
			return
	var wardrobe := Wardrobe.new()
	wardrobe.name = "HidingWardrobe"
	wardrobe.configure(self, world.current_room.layout_point(&"wardrobe", Vector2(1820, world.current_room.floor_y)))
	world.current_room.get_node("Contents").add_child(wardrobe)
	_hidden_point = wardrobe

func _death_started(_cause: StringName) -> void:
	exit_wardrobe(false)
	_closet_transition = 0
	if not record.is_empty() and record.mode == "grab":
		loop.interaction.modal_open = false
		player.visual.position = Vector2.ZERO

func enter_wardrobe(point: HotelInteractable) -> bool:
	if not point.is_available(player) or player.is_hiding or not player.control_enabled or loop.busy or world.transitioning or get_tree().paused: return false
	if record.mode == "grab": return false
	_seen_hiding = sees_player() or (record.room == str(world.current_room.room_id) and record.mode in ["chase", "windup"] and absf(float(record.x) - player.position.x) < definition.sight_range and _line_clear(monster_point() + Vector2(0, -70), player.global_position + Vector2(0, -30)))
	loop.interaction.item_use.cancel()
	player.is_hiding = true
	player.crouching = false
	player.velocity.x = 0
	player.visual.hide()
	_hidden_point = point
	_closet_transition = 0.48
	loop.state.world_flags.hiding = {"room": str(world.current_room.room_id), "x": player.position.x}
	if _seen_hiding:
		loop.hud.show_notice("它看见你进了衣柜")
		# 立即进入可存档的致命演出，避免用入柜瞬间存读档抹掉目击结果。
		_begin_grab(true)
	else:
		loop.hud.show_notice("躲入衣柜 · E / Esc离开")
		if record.room == str(world.current_room.room_id): _start_search()
	point.queue_redraw()
	loop.queue_autosave()
	return true

func exit_wardrobe(save: bool = true) -> void:
	if player == null: return
	player.is_hiding = false
	player.visual.show()
	_closet_transition = 0
	loop.state.world_flags.erase("hiding")
	if is_instance_valid(_hidden_point): _hidden_point.queue_redraw()
	if save: loop.queue_autosave()

func _input(event: InputEvent) -> void:
	if not player.is_hiding or get_tree().paused or loop.interaction.modal_open or record.mode == "grab": return
	if event is InputEventKey and not event.is_echo() and (event.is_action_pressed("use_passage") or event.is_action_pressed("ui_cancel")):
		exit_wardrobe()
		get_viewport().set_input_as_handled()

func _physics_process(delta: float) -> void:
	if loop == null or loop.busy or world.transitioning or loop.state.world_flags.get("escaped", false):
		return
	if record.is_empty(): return
	_animation_time += delta
	_door_grace = maxf(0, _door_grace - delta)
	record.grace = maxf(0, float(record.grace) - delta)
	if _closet_transition > 0:
		_closet_transition = maxf(0, _closet_transition - delta)
		if _closet_transition <= 0 and _seen_hiding: _begin_grab(true)
	_poll_projectiles()
	match str(record.mode):
		"cooldown":
			record.timer = maxf(0, float(record.timer) - delta)
			if record.timer <= 0: _choose_respawn()
		"repelled":
			record.timer -= delta
			if record.timer <= 0: _retire()
		"grab":
			record.timer = maxf(0, float(record.timer) - delta)
			player.visual.position.x = sin(_animation_time * 30) * 3
			if record.timer <= 0: _finish_grab()
		"windup":
			if not _can_grab():
				record.mode = "chase"
			else:
				record.timer -= delta
				if record.timer <= 0: _begin_grab(false)
		_:
			_tick_active(delta)
	_restore_actor()

func _tick_active(delta: float) -> void:
	if float(record.get("portal_left", 0)) > 0:
		record.portal_left = maxf(0, float(record.portal_left) - delta)
		return
	var room := str(world.current_room.room_id)
	var seen := sees_player()
	if seen and record.mode != "emerging":
		record.mode = "chase"
		record.goal_room = room
		record.goal_x = player.position.x
		record.lost = 0.0
	if record.mode == "chase":
		if room == record.room and not player.is_hiding:
			record.goal_x = player.position.x
			record.goal_room = room
			# 已经追上后的记忆不需要玩家重新转身照它。
			record.lost = 0.0
		else:
			record.lost += delta
		if player.is_hiding and record.room == room:
			_start_search()
		elif _can_grab():
			record.mode = "windup"
			record.timer = definition.grab_windup
		elif float(record.lost) > 8:
			_start_search()
		else:
			_move_toward_goal(definition.chase_speed, delta)
	elif record.mode == "search":
		record.search_left = maxf(0, float(record.search_left) - delta)
		if record.search_left <= 0:
			_leave_room()
		else:
			if absf(float(record.x) - float(record.goal_x)) < 8:
				record.goal_x = clampf(float(record.x) + float(record.facing) * 140, 70, navigation.rooms[record.room].width - 70)
				record.facing = -int(record.facing)
			_move_local(float(record.goal_x), definition.patrol_speed * 0.7, delta)
	elif record.mode in ["investigate", "emerging", "leaving"]:
		if _move_toward_goal(definition.investigate_speed, delta):
			if record.mode == "investigate": _start_search()
			else: _resume_patrol()
	elif record.mode == "patrol":
		if _move_toward_goal(definition.patrol_speed, delta):
			record.patrol_leg = int(record.patrol_leg) + 1
			if int(record.patrol_leg) % 2 == 0:
				record.goal_room = "corridor_3" if record.room == "corridor_4" else "corridor_4"
			else:
				record.goal_room = record.room
			var data: Dictionary = navigation.rooms[record.goal_room]
			record.goal_x = data.width - 180 if int(record.patrol_leg) % 2 else 200.0
	if record.mode not in ["chase", "windup"] and notices_light():
		record.mode = "investigate"
		record.goal_room = room
		record.goal_x = player.position.x

func _start_search() -> void:
	record.mode = "search"
	record.search_left = definition.room_search_seconds
	record.goal_room = record.room
	record.goal_x = clampf(float(record.x) + 100, 70, navigation.rooms[record.room].width - 70)

func _leave_room() -> void:
	if str(record.room).begins_with("corridor_"):
		_resume_patrol()
		return
	for edge in navigation.edges[record.room]:
		if str(edge.to).begins_with("corridor_") and navigation.passable(edge):
			record.mode = "leaving"
			record.goal_room = edge.to
			record.goal_x = edge.to_x
			return
	_retire()

func _resume_patrol() -> void:
	record.mode = "patrol"
	if not str(record.room).begins_with("corridor_"):
		_leave_room()
		return
	record.goal_room = "corridor_4" if record.room == "corridor_2" else record.room
	record.goal_x = 200.0 if float(record.x) > navigation.rooms[record.room].width / 2 else navigation.rooms[record.goal_room].width - 180

func _move_local(x: float, speed: float, delta: float) -> bool:
	var distance := x - float(record.x)
	if absf(distance) > 0.01: record.facing = 1 if distance > 0 else -1
	record.x = move_toward(float(record.x), x, speed * delta)
	return absf(float(record.x) - x) < 0.1

func _move_toward_goal(speed: float, delta: float) -> bool:
	if record.room == record.goal_room:
		return _move_local(float(record.goal_x), speed, delta)
	var path: Array = navigation.path(record.room, record.goal_room)
	if path.is_empty():
		_resume_patrol()
		return false
	var edge: Dictionary = path[0]
	if _move_local(float(edge.x), speed, delta):
		record.room = edge.to
		record.x = float(edge.to_x)
		record.portal_left = definition.portal_seconds
	return false

func _can_grab() -> bool:
	# 非暂停输入锁（猫眼、常驻栏拖拽）不提供无敌；抓取会先关闭这些操作。
	return not player.is_hiding and not player.dead and not get_tree().paused and _door_grace <= 0 and float(record.grace) <= 0 and record.room == str(world.current_room.room_id) and monster_point().distance_to(player.global_position) <= definition.grab_distance

func sees_player() -> bool:
	if player.is_hiding or player.dead or record.is_empty() or record.room != str(world.current_room.room_id) or record.mode in ["cooldown", "repelled", "grab", "emerging"] or float(record.get("portal_left", 0)) > 0: return false
	var distance := player.position.x - float(record.x)
	if absf(monster_point().y - player.position.y) > 85: return false
	var reach := definition.sight_range * (0.65 if player.crouching else 1.0)
	if absf(distance) > reach or (absf(distance) > 60 and distance * int(record.facing) < 0): return false
	return _line_clear(monster_point() + Vector2(0, -70), player.global_position + Vector2(0, -30))

func _line_clear(from: Vector2, to: Vector2) -> bool:
	var query := PhysicsRayQueryParameters2D.create(from, to, 1)
	return world.current_room.get_world_2d().direct_space_state.intersect_ray(query).is_empty()

func notices_light() -> bool:
	if player.is_hiding or light.mode == &"off" or record.room != str(world.current_room.room_id) or record.mode in ["grab", "repelled", "cooldown"]: return false
	var distance := float(record.x) - player.position.x
	return absf(distance) <= definition.light_notice_range and distance * player.facing_direction >= -25 and _line_clear(monster_point() + Vector2(0, -70), light.origin)

func hear_noise(room_id: StringName, point: Vector2, strength: float, kind: StringName) -> void:
	if loop == null or record.is_empty() or get_tree().paused or loop.busy or world.transitioning or record.mode in ["chase", "windup", "grab", "repelled", "cooldown", "emerging"]: return
	if player.is_hiding and room_id == world.current_room.room_id and kind in [&"walk", &"run"]: return
	var distance: float = navigation.sound_distance(record.room, float(record.x), str(room_id), point.x, definition.portal_sound_cost)
	if kind in [&"alarm", &"radio"]:
		# 响亮设备可跨相邻房间；必须沿可通过的门户传播，不穿过锁闭区域。
		distance *= 0.25
	if distance > strength * definition.hearing_per_strength: return
	# 持续设备事件不反复重置5秒巡查；离开同一声源后也不立即折返。
	var signature := "%s:%s:%d" % [kind, room_id, int(point.x)]
	var repeat_delay := 25.0 if kind in [&"alarm", &"radio"] else 0.75
	if signature == _last_noise and loop.state.total_seconds - _last_noise_time < repeat_delay: return
	if record.mode in ["search", "leaving"] and record.room == str(room_id): return
	_last_noise = signature
	_last_noise_time = loop.state.total_seconds
	record.mode = "investigate"
	record.goal_room = str(room_id)
	record.goal_x = point.x
	record.search_left = definition.room_search_seconds
	state_changed.emit("investigate")

func _footstep(point: Vector2, running: bool) -> void:
	items.noise_emitted.emit(world.current_room.room_id, world.current_room.to_local(point), 1.5 if running else 0.65, &"run" if running else &"walk")

func _begin_grab(fatal: bool) -> void:
	if record.mode in ["grab", "cooldown", "repelled"] or loop.busy: return
	exit_wardrobe(false)
	loop._close_interfaces()
	# 猫眼原本锁住移动；先关猫眼还原它的输入状态，再记住演出后的恢复值。
	_grab_restore_control = player.control_enabled
	record.mode = "grab"
	record.timer = definition.grab_seconds
	record.fatal = fatal
	_lock_grab()
	attack_started.emit(fatal)
	loop.queue_autosave()

func _lock_grab() -> void:
	loop.interaction.item_use.cancel()
	player.set_control_enabled(false)
	loop.interaction.modal_open = true

func grab_progress() -> float:
	return clampf(1.0 - float(record.get("timer", 0)) / definition.grab_seconds, 0, 1)

func _finish_grab() -> void:
	var fatal: bool = record.fatal
	record.mode = "cooldown"
	record.timer = definition.return_seconds
	loop.interaction.modal_open = false
	player.visual.position = Vector2.ZERO
	player.set_control_enabled(_grab_restore_control)
	if fatal: player.die(&"wardrobe_seen")
	else: player.apply_injury(1, &"monster")
	loop.queue_autosave()

func _retire() -> void:
	record.mode = "cooldown"
	record.timer = definition.return_seconds
	record.grace = 0.0
	state_changed.emit("cooldown")
	loop.queue_autosave()

func _choose_respawn() -> void:
	var candidates: Array = []
	for room in definition.spawn_rooms:
		if not navigation.rooms.has(str(room)) or room == world.current_room.room_id: continue
		for edge in navigation.edges[str(room)]:
			if not str(edge.to).begins_with("corridor_") or not navigation.passable(edge): continue
			if str(edge.to) == str(world.current_room.room_id):
				var screen_point: Vector2 = get_viewport().get_canvas_transform() * Vector2(edge.to_x, navigation.rooms[edge.to].floor - 60)
				if get_viewport().get_visible_rect().grow(100).has_point(screen_point): continue
			candidates.append({"room": str(room), "edge": edge})
	if candidates.is_empty():
		record.timer = 1.0
		return
	var candidate: Dictionary = candidates.pick_random()
	var edge: Dictionary = candidate.edge
	record.room = candidate.room
	record.x = clampf(float(edge.x) - 100, 70, navigation.rooms[candidate.room].width - 70)
	record.mode = "emerging"
	record.goal_room = edge.to
	record.goal_x = float(edge.to_x)
	record.grace = definition.spawn_grace
	record.portal_left = 0.0
	record.lost = 0.0
	respawned.emit(StringName(record.room))
	loop.queue_autosave()

func _on_item_effect(kind: StringName, context: Dictionary) -> void:
	if kind not in [&"melee", &"spray", &"flame"]: return
	if not _effect_can_hit(context.room_id): return
	var distance: float = float(record.x) - context.position.x
	var reach := 75.0 if kind == &"melee" else 190.0
	if absf(distance) <= reach and distance * context.direction.x >= -12 and _line_clear(context.position + Vector2(0, -34), monster_point() + Vector2(0, -50)):
		_repel(StringName(context.type_id))

func _effect_can_hit(room: StringName) -> bool:
	return not loop.busy and not get_tree().paused and not player.is_hiding and record.room == str(room) and record.mode not in ["grab", "repelled", "cooldown"]

func _repel(type_id: StringName) -> void:
	record.mode = "repelled"
	record.timer = definition.repel_seconds
	# 同一退场/重现规则，不保留旧方案的战斗伤害或畏惧递减。
	repelled.emit(type_id)
	state_changed.emit("repelled")

func _poll_projectiles() -> void:
	if not _effect_can_hit(world.current_room.room_id): return
	for index in range(loop.state.item_effects.size()):
		var effect: Dictionary = loop.state.item_effects[index]
		if effect.kind != &"bottle_flight" or effect.room_id != record.room: continue
		var ratio := 1.0 - maxf(0, float(effect.flight_left)) / 0.45
		var x: float = effect.position.x + (effect.landing.x - effect.position.x) * ratio
		if absf(x - float(record.x)) < 30 and not _projectile_hits.has(index):
			_projectile_hits[index] = true
			_repel(&"bottle")

func monster_point() -> Vector2:
	var floor_y: float = navigation.surface_y(str(record.get("room", "corridor_4")), float(record.get("x", 0)), int(record.get("stair_route", 0)))
	return Vector2(float(record.get("x", 0)), floor_y)

func should_outline() -> bool:
	if record.is_empty() or player.is_hiding or record.mode not in ["chase", "windup"] or record.room != str(world.current_room.room_id): return false
	return (float(record.x) - player.position.x) * player.facing_direction < -25 and _line_clear(monster_point() + Vector2(0, -70), player.global_position + Vector2(0, -30))

func _restore_actor() -> void:
	# 新局清空GameState后，房间先恢复、loop_started再建立新怪物记录。
	if record.is_empty():
		actor.hide()
		if is_instance_valid(peek_actor): peek_actor.hide()
		return
	var visible_mode: bool = record.get("mode", "cooldown") != "cooldown"
	actor.visible = visible_mode and record.room == str(world.current_room.room_id)
	actor.position = monster_point()
	actor.present(definition, int(record.facing), str(record.mode), _animation_time, record.mode in ["patrol", "chase", "search", "leaving", "investigate", "emerging"])
	if is_instance_valid(peek_actor):
		peek_actor.visible = visible_mode and record.room == peek_room
		peek_actor.position = monster_point()
		peek_actor.present(definition, int(record.facing), str(record.mode), _animation_time, true)

func _peek_opened(viewport: SubViewport, room_id: StringName) -> void:
	peek_actor = ActorScene.instantiate()
	viewport.add_child(peek_actor)
	peek_room = str(room_id)
	_restore_actor()
