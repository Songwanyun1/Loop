extends Node

## 唯一游戏时基。暂停、死亡演出及房间切换不推进；离线不使用系统时间追赶。
signal alarm_changed
var state: Node
var items: Node
var world: Node
var loop: Node

func configure(owner_loop: Node) -> void:
	loop = owner_loop
	state = loop.state
	items = loop.items
	world = loop.world

func _physics_process(delta: float) -> void:
	if state != null and not loop.busy and not world.transitioning:
		advance(delta)

func advance(seconds: float) -> void:
	if get_tree().paused or seconds < 0 or not is_finite(seconds):
		return
	state.loop_seconds += seconds
	state.total_seconds += seconds
	for id in items.instances:
		var record: Dictionary = items.instances[id]
		if record.type_id != &"alarm":
			continue
		var phase: String = record.get("alarm_phase", "idle")
		if phase == "idle":
			continue
		var left: float = record.get("alarm_left", 0.0) - seconds
		if phase == "countdown" and left <= 0:
			phase = "ringing"
			left += 20.0
			record.alarm_phase = phase
			alarm_changed.emit()
		if phase == "ringing" and left <= 0:
			record.alarm_phase = "idle"
			record.alarm_left = 0.0
			alarm_changed.emit()
		else:
			record.alarm_left = left
			if phase == "ringing":
				var room_id: StringName = world.current_room.room_id if record.owner == &"inventory" else StringName(record.room_id)
				var point: Vector2 = world.current_room.to_local(loop.player.global_position) if record.owner == &"inventory" else record.position
				items.noise_emitted.emit(room_id, point, 3.0, &"alarm")

func arm(id: StringName, seconds: float) -> bool:
	if not items.instances.has(id) or items.instances[id].type_id != &"alarm" or not is_finite(seconds) or seconds < 1 or seconds > 60:
		return false
	items.instances[id].alarm_phase = "countdown"
	items.instances[id].alarm_delay = seconds
	items.instances[id].alarm_left = seconds
	alarm_changed.emit()
	return true

func cancel_alarms() -> void:
	for record in items.instances.values():
		if record.type_id == &"alarm":
			record.alarm_phase = "idle"
			record.alarm_left = 0.0
	alarm_changed.emit()

func display_time(total: bool = false) -> String:
	var elapsed: float = state.total_seconds if total else state.loop_seconds
	var minutes := int(floor(elapsed * state.time_scale / 60.0)) + 20 * 60
	return "%02d:%02d" % [(minutes / 60) % 24, minutes % 60]
