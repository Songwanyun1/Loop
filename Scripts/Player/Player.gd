extends CharacterBody2D

## 系统 1｜玩家控制与状态：输入、移动及自身行动状态。
## 物品存放交给 Items，死亡重生顺序交给 Loop。
## 手电持灯姿态固定水平并随左右朝向切换；E/R目标选择归Interaction。

signal movement_state_changed(state: MovementState)
signal control_enabled_changed(enabled: bool)
signal death_requested(cause: StringName)
signal footstep(position: Vector2, running: bool)
var dead: bool = false
var is_hiding: bool = false
var crouching: bool = false
var _step_distance: float = 0.0

enum MovementState { IDLE, WALKING, RUNNING, CROUCHING }

@export_range(1.0, 1000.0, 1.0) var walk_speed: float = 180.0
@export_range(1.0, 1000.0, 1.0) var run_speed: float = 300.0
@export_range(0.0, 4000.0, 10.0) var gravity: float = 1200.0
@export var camera_vertical_offset: float = -180.0
@export_range(20, 180) var crouch_speed: float = 85.0
@export_group("可替换角色素材")
@export var body_texture: Texture2D
@export var animation_frames: SpriteFrames
@export var artwork_size: Vector2 = Vector2(28, 56)
@export var artwork_offset: Vector2 = Vector2(0, -28)
@export var animation_names: Dictionary[StringName, StringName] = {
	&"idle": &"idle", &"walk": &"walk", &"run": &"run", &"crouch": &"crouch", &"injured": &"injured"
}

var facing_direction: int = 1
var movement_state: MovementState = MovementState.IDLE
var control_enabled: bool = true

@onready var visual: Node2D = $Visual
@onready var camera: Camera2D = $Camera2D


func _ready() -> void:
	# 镜头脱离玩家的纵向变换，只跟随横向位置。
	camera.global_position = global_position + Vector2(0.0, camera_vertical_offset)
	_update_artwork()

func _update_artwork() -> void:
	var artwork: AnimatedSprite2D = $Visual/Artwork
	artwork.position = artwork_offset
	if artwork.sprite_frames != animation_frames: artwork.sprite_frames = animation_frames
	var has_art: bool = animation_frames != null or body_texture != null
	$Visual/Body.visible = not has_art
	$Visual/Facing.visible = not has_art
	artwork.visible = animation_frames != null
	$Visual/StaticArtwork.visible = animation_frames == null and body_texture != null
	$Visual/StaticArtwork.texture = body_texture
	$Visual/StaticArtwork.position = artwork_offset
	if body_texture != null:
		$Visual/StaticArtwork.scale = artwork_size / body_texture.get_size()
	if animation_frames == null: return
	var key: StringName = [&"idle", &"walk", &"run", &"crouch"][movement_state]
	if injury_level > 0 and movement_state == MovementState.WALKING and animation_frames.has_animation(animation_names.get(&"injured", &"injured")):
		key = &"injured"
	var animation: StringName = animation_names.get(key, &"idle")
	# 未提供潜行动画时沿用低速走路，原有下蹲压缩仍由Visual处理。
	if key == &"crouch" and not animation_frames.has_animation(animation):
		animation = animation_names.get(&"walk", &"walk")
	if not animation_frames.has_animation(animation): animation = animation_names.get(&"idle", &"idle")
	if not animation_frames.has_animation(animation): return
	artwork.speed_scale = absf(velocity.x) / (run_speed if movement_state == MovementState.RUNNING else walk_speed) if movement_state != MovementState.IDLE else 1.0
	artwork.play(animation)
	if animation_frames.get_frame_count(animation) > 0:
		var texture := animation_frames.get_frame_texture(animation, artwork.frame)
		if texture != null: artwork.scale = artwork_size / texture.get_size()


func _physics_process(delta: float) -> void:
	var direction: float = 0.0
	if control_enabled and not is_hiding:
		direction = Input.get_axis("move_left", "move_right")
	crouching = control_enabled and not is_hiding and Input.is_action_pressed("crouch")
	var wants_to_run: bool = control_enabled and not is_hiding and not crouching and injury_level < 2 and Input.is_action_pressed("run")
	var effective_run := run_speed * (0.8 if injury_level == 1 else 1.0)
	velocity.x = direction * (effective_run if wants_to_run else walk_speed)
	if crouching: velocity.x = direction * crouch_speed
	visual.scale.y = 0.65 if crouching else 1.0
	if not is_on_floor():
		velocity.y += gravity * delta
	else:
		velocity.y = 0.0

	if not is_zero_approx(direction):
		facing_direction = 1 if direction > 0.0 else -1
		visual.scale.x = float(facing_direction)

	var previous_x := position.x
	move_and_slide()
	queue_redraw()
	# 根据实际位移判断状态：顶住墙时显示待机。
	var next_state: MovementState = MovementState.IDLE
	var moved_x := position.x - previous_x
	if not is_zero_approx(moved_x):
		next_state = MovementState.CROUCHING if crouching else (MovementState.RUNNING if wants_to_run else MovementState.WALKING)
		if not crouching and not is_hiding:
			_step_distance += absf(moved_x)
			if _step_distance >= (72.0 if wants_to_run else 92.0):
				_step_distance = 0
				footstep.emit(global_position, wants_to_run)
	if crouching or is_hiding: _step_distance = 0
	_set_movement_state(next_state)
	_update_artwork()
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


# 系统 4 接入：手部姿态和照明落点，物品持有和启停仍归 Items。
var _aiming_light: bool = false

func get_flashlight_origin(handheld: bool) -> Vector2:
	if handheld:
		return global_position + Vector2(facing_direction * 22, -26 if crouching else -40)
	return global_position + Vector2(facing_direction * 8, -18)

func get_aim_direction(_origin: Vector2) -> Vector2:
	return Vector2(facing_direction, 0)

func set_flashlight_pose(enabled: bool) -> void:
	_aiming_light = enabled
	queue_redraw()

func _draw() -> void:
	if _aiming_light and animation_frames == null and body_texture == null:
		var origin := get_flashlight_origin(true)
		draw_line(Vector2(0, -40), to_local(origin) - get_aim_direction(origin) * 5, Color(0.35, 0.9, 0.8), 6, true)


# 三级存活状态；致命伤交给Loop。速度在此处理，禁手掉落由Items响应。
signal injury_changed(level: int)
var injury_level: int = 0

func apply_injury(amount: int = 1, cause: StringName = &"injury") -> void:
	if dead:
		return
	var fatal := injury_level + amount >= 3
	injury_level = clampi(injury_level + amount, 0, 2)
	injury_changed.emit(injury_level)
	if fatal:
		death_requested.emit(cause)

func restore_injury(amount: int = 1) -> bool:
	if injury_level <= 0:
		return false
	injury_level = maxi(0, injury_level - amount)
	injury_changed.emit(injury_level)
	return true


func die(cause: StringName = &"monster") -> void:
	if not dead:
		death_requested.emit(cause)


func reset_for_loop() -> void:
	dead = false
	is_hiding = false
	crouching = false
	_step_distance = 0
	visual.show()
	visual.position = Vector2.ZERO
	injury_level = 0
	injury_changed.emit(0)
	facing_direction = 1
	visual.scale.x = 1
	velocity = Vector2.ZERO
	set_control_enabled(true)
