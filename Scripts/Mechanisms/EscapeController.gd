extends Node

## 系统7出口：只汇总前置、工具与持续开门，不负责三题内部判定。
var mainline: Node
var active: bool = false
var target: Node
var _position: Vector2
var _injury: int
var _tool: StringName

func configure(controller: Node) -> void:
	mainline = controller
	process_mode = Node.PROCESS_MODE_ALWAYS
	mainline.loop.death_started.connect(func(_cause): cancel())

func begin(point: Node) -> bool:
	var reason := error_for(point)
	if not reason.is_empty():
		mainline.loop.hud.show_notice(reason)
		return false
	if active:
		return false
	active = true
	target = point
	_position = mainline.loop.player.global_position
	_injury = mainline.loop.player.injury_level
	_tool = mainline.items.inventory.slots[1]
	return true

func error_for(point: Node) -> String:
	if mainline.loop.busy or mainline.world.transitioning or mainline.loop.player.dead or get_tree().paused or not mainline.loop.player.control_enabled or not is_instance_valid(point) or not mainline.world.current_room.is_ancestor_of(point) or not point.is_available(mainline.loop.player):
		return "当前无法开门"
	if not mainline.solved(&"record_2f"):
		return "先解除安全通道记录锁"
	if mainline.loop.player.injury_level >= 2 or not mainline.items.has_held_type(&"crowbar"):
		return "请双手持撬棍开门"
	return ""

func cancel() -> void:
	if not active:
		return
	active = false
	mainline.loop.hud.show_interaction_prompt("")
	mainline.loop.queue_autosave()

func _physics_process(delta: float) -> void:
	if not active:
		return
	var player = mainline.loop.player
	if not Input.is_action_pressed("use_passage") or not error_for(target).is_empty() or player.global_position.distance_to(_position) > 2 or player.injury_level != _injury or mainline.items.inventory.slots[1] != _tool:
		cancel()
		return
	var progress := minf(mainline.definition.exit_seconds, float(mainline.state.world_flags.get("exit_progress", 0.0)) + delta)
	mainline.state.world_flags.exit_progress = progress
	mainline.loop.hud.show_interaction_prompt("撬开通道  %d%% · 松开E可中断" % int(progress / mainline.definition.exit_seconds * 100))
	if progress >= mainline.definition.exit_seconds:
		active = false
		mainline.state.world_flags.escaped = true
		mainline.state.set_puzzle_solved(&"escaped")
		mainline.update_goal()
		mainline.loop.queue_autosave()
		mainline.window.show_ending()
