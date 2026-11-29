extends CharacterBody2D

@export var walk_speed: float = 220.0
@export var gravity: float = 1400.0
var input_locked: bool = false
var current_target: HotelInteractable
var game: Node
var run_speed: float = 330.0

func _physics_process(delta: float) -> void:
	if input_locked:
		velocity = Vector2.ZERO
		return
	var direction := Input.get_axis("ui_left", "ui_right")
	if Input.is_physical_key_pressed(KEY_A):
		direction = -1.0
	if Input.is_physical_key_pressed(KEY_D):
		direction = 1.0
	velocity.x = direction * (run_speed if Input.is_physical_key_pressed(KEY_SHIFT) else walk_speed)
	if not is_on_floor():
		velocity.y += gravity * delta
	else:
		velocity.y = 0.0
	move_and_slide()
	update_target()

func update_target() -> void:
	current_target = null
	var nearest_score := INF
	for candidate in get_tree().get_nodes_in_group("interactables"):
		if not is_instance_valid(candidate) or not candidate.is_visible_in_tree():
			continue
		var distance := global_position.distance_to(candidate.global_position)
		var score: float = distance - candidate.get_interaction_priority() * 15.0
		if distance < 95.0 and score < nearest_score:
			nearest_score = score
			current_target = candidate
	if is_instance_valid(game):
		game.get_node("HUD").show_prompt(current_target.get_prompt(self) if current_target else "")

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_R and is_instance_valid(game):
		game.restart_run()
		return
	if input_locked:
		return
	if event.physical_keycode == KEY_F9 and is_instance_valid(game):
		game.toggle_monster_damage()
	elif event.physical_keycode == KEY_F10 and is_instance_valid(game):
		game.get_node("LoopController").die("手动验证死亡", "按 F9 可以在无怪物死亡判定的模式下验证场景和物品。")
	elif event.physical_keycode == KEY_E:
		update_target()
		if is_instance_valid(current_target):
			current_target.interact(self)
	elif event.physical_keycode == KEY_Q and is_instance_valid(game):
		game.drop_carried_item()
