extends RefCounted
var mainline: Node

func submit(values: Array) -> String:
	if not mainline.can_submit("record"):
		return "请在安全通道记录锁前操作"
	if not mainline.solved(&"photo_402") or not mainline.solved(&"cabinet_staff"):
		return "先完成住客照片和工具柜调查"
	if not mainline.state.has_evidence(&"exit_notice"):
		return "先阅读通道旁的核对说明"
	if values != ["403", "20:00", "2F"]:
		return "登记信息不符，请查阅已发现的证据"
	mainline.state.set_puzzle_solved(&"record_2f")
	mainline.update_goal()
	return ""
