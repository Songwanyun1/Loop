@tool
extends "res://Scripts/World/Passage.gd"

## 系统 2｜门自身的锁定状态及房卡类型配置；World 查询 Items 后执行解锁。
enum State { UNLOCKED, LOCKED }
@export var required_item: StringName
@export var required_card: StringName
@export var default_state: State = State.UNLOCKED


func get_kind() -> StringName:
	return &"door"


func get_default_state() -> int:
	return default_state


func get_blocked_reason() -> String:
	if not required_item.is_empty():
		return "需要手持对应钥匙"
	return "需要对应房卡（按 E 尝试）" if not required_card.is_empty() else "门已锁定，无法进入"
