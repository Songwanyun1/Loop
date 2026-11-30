extends CharacterBody2D

@export var walk_speed: float = 220.0
@export var gravity: float = 1400.0
var input_locked: bool = false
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
	game.interaction.update_target(self)

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_R and is_instance_valid(game):
		game.restart_run()
		return
	if event.physical_keycode in [KEY_ESCAPE, KEY_TAB] and is_instance_valid(game) and game.hud.menu_open:
		game.hud.close_menu()
		return
	if event.physical_keycode >= KEY_1 and event.physical_keycode <= KEY_4 and is_instance_valid(game) and not game.busy and not game.mechanisms.won:
		game.hud.select_inventory_slot(event.physical_keycode - KEY_1)
		return
	if input_locked:
		return
	if event.physical_keycode == KEY_F9 and is_instance_valid(game):
		game.monster.toggle_damage()
	elif event.physical_keycode == KEY_F10 and is_instance_valid(game):
		game.loop.die("手动验证死亡", "按 F9 可以在无怪物死亡判定的模式下验证场景和物品。")
	elif event.physical_keycode == KEY_E:
		game.interaction.update_target(self)
		if is_instance_valid(game.interaction.current_target):
			game.interaction.current_target.interact(self)
	elif event.physical_keycode == KEY_Q and is_instance_valid(game):
		game.items.drop_carried_item()
