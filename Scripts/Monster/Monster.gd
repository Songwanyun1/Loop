extends CharacterBody2D
## 怪物结构占位，尚未启用巡逻或伤害。

enum State { PATROL, INVESTIGATE, CHASE, ATTACK, CHARGE, IMPALED, RETREAT }

@export var move_speed: float = 140.0
var current_state: State = State.PATROL
