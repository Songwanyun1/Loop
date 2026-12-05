extends Node

## 系统8数据记录：循环、双时钟、尸体、物品归属、证据、谜题与本局随机结果。
## 不保存场景节点引用；SaveManager验证和读写JSON，Loop编排新局、死亡与读档。
signal passage_state_changed(passage_id: StringName)
signal evidence_discovered(evidence_id: StringName)
signal progress_changed

var loop_initialized: bool = false
var loop_number: int = 1
# 保存实际游玩秒数；钟面统一乘 time_scale。设备和操作不乘倍率。
var loop_seconds: float = 0.0
var total_seconds: float = 0.0
var time_scale: float = 5.0
var random_results: Dictionary = {}
var puzzle_flags: Dictionary = {}
var world_flags: Dictionary = {}
var death_memories: Dictionary = {}
var corpse: Dictionary = {}
var player_record: Dictionary = {}

const SAVE_FIELDS = ["loop_initialized", "loop_number", "loop_seconds", "total_seconds", "time_scale",
	"random_results", "puzzle_flags", "world_flags", "death_memories", "corpse", "player_record",
	"items_initialized", "item_effects", "item_instances", "item_slots", "item_records", "evidence_content"]

# 系统4共享状态，由Loop快照统一持久化。
var items_initialized: bool = false
var item_effects: Array[Dictionary] = []
var item_instances: Dictionary = {}
var item_slots: Array[StringName] = [&"", &"", &"", &""]
var item_records: Dictionary = {}
var evidence_content: Dictionary = {}
var _passages: Dictionary = {}
var _discovered_evidence: Dictionary[StringName, bool] = {}


func discover_evidence(evidence_id: StringName) -> bool:
	if evidence_id.is_empty() or _discovered_evidence.has(evidence_id):
		return false
	_discovered_evidence[evidence_id] = true
	evidence_discovered.emit(evidence_id)
	return true


func has_evidence(evidence_id: StringName) -> bool:
	return _discovered_evidence.has(evidence_id)


func get_discovered_evidence() -> Array[StringName]:
	return _discovered_evidence.keys()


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


func start_new_run() -> void:
	loop_initialized = true
	loop_number = 1
	loop_seconds = 0.0
	total_seconds = 0.0
	time_scale = 5.0
	items_initialized = false
	item_instances.clear()
	item_effects.clear()
	item_slots.assign([&"", &"", &"", &""])
	item_records.clear()
	evidence_content.clear()
	_passages.clear()
	_discovered_evidence.clear()
	puzzle_flags.clear()
	world_flags.clear()
	death_memories.clear()
	corpse.clear()
	player_record.clear()
	# 两个藏点/房；保存实际结果，读档和死亡均不再调用随机生成。
	var rooms = ["room_403", "room_401", "room_402", "room_405", "room_301", "staff_room", "cleaning_room", "dining_room"]
	var index := randi_range(0, 15)
	random_results = {"registration_day": randi_range(1, 28), "bp_number": randi_range(0, 99),
		"candidate": index, "room_id": rooms[index / 2], "furniture_index": index % 2}
	progress_changed.emit()


func set_puzzle_solved(id: StringName) -> bool:
	if id.is_empty() or puzzle_flags.get(id, false):
		return false
	puzzle_flags[id] = true
	progress_changed.emit()
	return true


func remember_death(cause: StringName, room_id: StringName, hint: String) -> void:
	var id := StringName("death_" + str(cause) + "_" + str(room_id))
	if not death_memories.has(id):
		var titles := {&"door_403": "门外危险", &"monster": "遭遇怪物", &"darkness": "黑暗侵蚀", &"glass": "地面碎玻璃", &"fall": "坠落", &"debug": "上一次失败", &"injury": "伤势恶化"}
		death_memories[id] = {"title": "死亡记忆 · " + titles.get(cause, "危险与退路"), "body": hint, "cause": cause, "room_id": room_id}
		evidence_content[id] = death_memories[id].duplicate(true)
		discover_evidence(id)


func export_snapshot() -> Dictionary:
	var result := {"save_version": 1}
	for field in SAVE_FIELDS:
		var value = get(field)
		result[field] = value.duplicate(true) if value is Dictionary or value is Array else value
	result["passages"] = _passages.duplicate(true)
	result["evidence_ids"] = get_discovered_evidence()
	return result


func import_snapshot(data: Dictionary) -> void:
	# 仅接受 SaveManager 完整验证后的数据。转换 JSON 字符串 ID 回 StringName。
	for field in SAVE_FIELDS:
		if field == "item_slots":
			item_slots.clear()
			for id in data[field]:
				item_slots.append(StringName(id))
		elif field == "item_effects":
			item_effects.clear()
			for effect in data[field]:
				item_effects.append(effect.duplicate(true))
		else:
			set(field, data[field])
	_discovered_evidence.clear()
	for id in data.evidence_ids:
		_discovered_evidence[StringName(id)] = true
	_passages = data.passages.duplicate(true)
	progress_changed.emit()
