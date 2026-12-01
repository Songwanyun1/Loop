extends Node

## 系统 8｜跨区域数据记录。本阶段仅启用通行状态，不处理死亡换轮或磁盘存档。
signal passage_state_changed(passage_id: StringName)

var _passages: Dictionary = {}


func register_passage(passage_id: StringName, kind: StringName, default_state: int) -> void:
	if passage_id.is_empty():
		push_error("通行入口缺少唯一 ID")
		return
	if _passages.has(passage_id):
		if _passages[passage_id].kind != kind:
			push_error("通行状态 ID 被不同类型占用：%s" % passage_id)
		return
	_passages[passage_id] = {"kind": kind, "state": default_state}


func get_passage_state(passage_id: StringName, fallback: int = 0) -> int:
	return int(_passages[passage_id].state) if _passages.has(passage_id) else fallback


func set_passage_state(passage_id: StringName, state: int) -> bool:
	if not _passages.has(passage_id) or state not in [0, 1]:
		return false
	if _passages[passage_id].state != state:
		_passages[passage_id].state = state
		passage_state_changed.emit(passage_id)
	return true
