extends RefCounted
var mainline: Node

func layout() -> Array:
	return mainline.state.world_flags.get("photo_layout", [[-1, false], [-1, false], [-1, false]]).duplicate(true)

func material(index: int) -> StringName:
	if index not in range(3):
		return &""
	for id in mainline.items.inventory.slots:
		if not id.is_empty() and mainline.items.definition_for(id).type_id == mainline.definition.photo_items[index].type_id:
			return id
	return &""

func place(slot: int, piece: int, inverted: bool) -> bool:
	if not mainline.can_submit("photo") or slot not in range(3) or piece not in range(3) or material(piece).is_empty() or mainline.solved(&"photo_402"):
		return false
	var positions := layout()
	for i in range(3):
		if int(positions[i][0]) == piece:
			positions[i] = [-1, false]
	positions[slot] = [piece, inverted]
	mainline.state.world_flags.photo_layout = positions
	mainline.loop.queue_autosave()
	return true

func submit() -> String:
	if not mainline.can_submit("photo"):
		return "请在照片台操作"
	if mainline.solved(&"photo_402"):
		return ""
	if not mainline.state.has_evidence(&"photo_frame_clue"):
		return "先观察照片底框的边缘"
	for i in range(3):
		if material(i).is_empty():
			return "先收集三片照片"
	var positions := layout()
	for i in range(3):
		if int(positions[i][0]) != i or positions[i][1] != false:
			return "图案接不上，再看看白边和墙线"
	# 三片实物一次安装；以后由照片台展示，不留在四格，也不重复回位。
	var ids: Array = []
	for i in range(3):
		ids.append(material(i))
	for id in ids:
		mainline.items.instances[id].owner = &"evidence"
		mainline.items.inventory.remove(id)
	mainline.remember(&"photo_result", "住客照片", "照片中的门牌是403。\n原始登记纸移交至：%s。\n这里只记录移交房间，仍需调查房内家具。" % mainline.room_name(mainline.state.random_results.room_id))
	mainline.state.set_puzzle_solved(&"photo_402")
	mainline.update_goal()
	mainline.items.changed.emit()
	return ""
