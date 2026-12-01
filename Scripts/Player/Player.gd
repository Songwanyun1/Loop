extends CharacterBody2D

## 系统 1｜玩家控制与状态：输入、移动及自身行动状态。
## 物品存放交给 Items，死亡重生顺序交给 Loop。

signal movement_state_changed(state: MovementState)
signal control_enabled_changed(enabled: bool)

enum MovementState { IDLE, WALKING, RUNNING }

@export_range(1.0, 1000.0, 1.0) var walk_speed: float = 180.0
@export_range(1.0, 1000.0, 1.0) var run_speed: float = 300.0
@export_range(0.0, 4000.0, 10.0) var gravity: float = 1200.0
@export var camera_vertical_offset: float = -180.0

var facing_direction: int = 1
var movement_state: MovementState = MovementState.IDLE
var control_enabled: bool = true

@onready var visual: Node2D = $Visual
@onready var camera: Camera2D = $Camera2D


func _ready() -> void:
	# 镜头脱离玩家的纵向变换，只跟随横向位置。
	camera.global_position = global_position + Vector2(0.0, camera_vertical_offset)


func _physics_process(delta: float) -> void:
	var direction: float = 0.0
	if control_enabled:
		direction = Input.get_axis("move_left", "move_right")
	var wants_to_run: bool = control_enabled and Input.is_action_pressed("run")
	velocity.x = direction * (run_speed if wants_to_run else walk_speed)
	if not is_on_floor():
		velocity.y += gravity * delta
	else:
		velocity.y = 0.0

	if not is_zero_approx(direction):
		facing_direction = 1 if direction > 0.0 else -1
		visual.scale.x = float(facing_direction)

	move_and_slide()
	# 根据实际位移判断状态：顶住墙时显示待机。
	var next_state: MovementState = MovementState.IDLE
	if not is_zero_approx(get_position_delta().x):
		next_state = MovementState.RUNNING if wants_to_run else MovementState.WALKING
	_set_movement_state(next_state)
	camera.global_position.x = global_position.x


func set_control_enabled(enabled: bool) -> void:
	if control_enabled == enabled:
		return
	control_enabled = enabled
	if not enabled:
		velocity.x = 0.0
		_set_movement_state(MovementState.IDLE)
	control_enabled_changed.emit(enabled)


func place_in_room(spawn_position: Vector2, camera_bounds: Rect2) -> void:
	# 场景系统的落点入口；切换时清除旧速度与镜头缓存。
	global_position = spawn_position
	velocity = Vector2.ZERO
	_set_movement_state(MovementState.IDLE)
	camera.limit_left = int(camera_bounds.position.x)
	camera.limit_top = int(camera_bounds.position.y)
	camera.limit_right = int(camera_bounds.end.x)
	camera.limit_bottom = int(camera_bounds.end.y)
	camera.global_position = spawn_position + Vector2(0.0, camera_vertical_offset)
	reset_physics_interpolation()
	camera.reset_smoothing()
	camera.force_update_scroll()


func _set_movement_state(state: MovementState) -> void:
	if movement_state == state:
		return
	movement_state = state
	movement_state_changed.emit(state)
