@tool
extends HotelInteractable
## 所有静态交互实例可在 Inspector 配置。房门引用真实的落点标记。

@export_enum("portal", "observe", "radio", "exit", "workbench", "trap") var action: String = "portal"
@export var target_anchor: NodePath
@export var arrival_offset: Vector2
@export var target_zone: StringName
@export var target_title: String
@export var label_text: String = "交互点"

func _ready() -> void:
	$Label.text = label_text
	if action == "workbench":
		$Visual.color = Color("#b19b68")
	elif action == "trap":
		$Visual.color = Color("#cb9768")
	elif action == "radio" or action == "observe":
		$Visual.color = Color("#708ac0")
		$Visual.polygon = PackedVector2Array([Vector2(-20, -25), Vector2(20, -25), Vector2(20, 20), Vector2(-20, 20)])
	elif action == "exit":
		$Visual.color = Color("#569e75")

func get_prompt(_player: Node) -> String:
	match action:
		"portal":
			return "[E] %s%s" % [prompt, "（已打开）" if GameState.get_flag(persistent_id) else ""]
		"radio":
			return "[E] 开收音机：将怪物从右侧引向长矛" if persistent_id == &"radio3" else "[E] 收音机吸引附近怪物 8 秒"
		"exit":
			return "[按住 E] 用撬棍打开出口（3 秒）"
		"workbench":
			return "[E] 工作台：小刀＋布条 → 绑刀；绑刀＋长杆 → 长矛"
		"trap":
			return "[E] 长矛已安装：到左侧收音机引诱怪物" if GameState.get_flag(&"spear_installed") else "[E] 将长矛安装到伞架底座（矛尖朝右）"
	return "[E] 观察门外的动静"

func can_interact(player: Node) -> bool:
	return not player.input_locked

func interact(player: Node) -> void:
	if not can_interact(player):
		return
	var game: Node = player.game
	match action:
		"portal":
			var anchor := get_node_or_null(target_anchor) as Node2D
			if anchor == null:
				game.hud.notify("这扇门没有设置到达点。")
				return
			GameState.set_flag(persistent_id, true)
			game.world.travel_to(anchor.global_position + arrival_offset, game.world.zone_bounds(target_zone), target_zone, target_title)
		"observe":
			game.interaction.observe_corridor()
		"radio":
			game.mechanisms.distract_monster(self)
		"workbench":
			game.crafting.open_workbench(self)
		"trap":
			game.mechanisms.install_spear(self)
		"exit":
			game.mechanisms.try_exit()
