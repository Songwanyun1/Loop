extends RefCounted
var mainline: Node

func submit(code: String) -> String:
	if not mainline.can_submit("cabinet"):
		return "请在工具柜前操作"
	if mainline.solved(&"cabinet_staff"):
		return ""
	if not mainline.solved(&"photo_402"):
		return "先完成402的照片调查"
	if not mainline.state.has_evidence(&"tool_rules") or not mainline.state.has_evidence(&"registry_note"):
		return "先核对领用单与原始登记纸"
	var random: Dictionary = mainline.state.random_results
	var expected := "%02d%02d" % [random.registration_day, random.bp_number]
	if code != expected:
		return "密码不符，请核对两位日期和BP编号"
	mainline.remember(&"cabinet_archive", "重复入住档案", "住客403。\n每晚原始登记时间：20:00。\n相同记录不断重复。")
	mainline.state.set_puzzle_solved(&"cabinet_staff")
	mainline.refresh_pickups()
	mainline.update_goal()
	return ""
