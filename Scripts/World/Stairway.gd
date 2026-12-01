@tool
extends "res://Scripts/World/Passage.gd"

## 系统 2｜楼梯自身的完好/损毁状态；实际损毁事件留给机关系统。
enum State { INTACT, DAMAGED }
@export var default_state: State = State.INTACT


func get_kind() -> StringName:
	return &"stairs"


func get_default_state() -> int:
	return default_state


func get_blocked_reason() -> String:
	return "楼梯已损毁，无法通行"
