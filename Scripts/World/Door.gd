@tool
extends "res://Scripts/World/Passage.gd"

## 系统 2｜门自身的锁定状态；钥匙、房卡与密码规则由后续系统接入。
enum State { UNLOCKED, LOCKED }
@export var default_state: State = State.UNLOCKED


func get_kind() -> StringName:
	return &"door"


func get_default_state() -> int:
	return default_state


func get_blocked_reason() -> String:
	return "门已锁定，无法进入"
