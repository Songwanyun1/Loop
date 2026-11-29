extends CharacterBody2D
## 基础横向移动。交互、躲藏和死亡将在后续迭代接入。

@export var walk_speed: float = 220.0
@export var gravity: float = 1400.0


func _physics_process(delta: float) -> void:
	var direction := Input.get_axis("ui_left", "ui_right")
	velocity.x = direction * walk_speed
	if not is_on_floor():
		velocity.y += gravity * delta
	else:
		velocity.y = 0.0
	move_and_slide()
