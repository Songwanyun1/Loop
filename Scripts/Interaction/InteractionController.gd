extends Node
## interaction 系统；由 Main 注入运行时依赖。
var game: Node
var actions: Dictionary = {}
var current_target: HotelInteractable

func observe_corridor() -> void:
	var relative := "门外左侧有脚步声。" if game.monster.global_position.x < 850 else "脚步在右侧，离门较远。"
	game.hud.notify(relative + " 四楼收音机能引开它；前往三楼寻找工作台和伞架底座。", 7.0)

func update_target(player: Node) -> void:
	current_target = null
	var nearest_score := INF
	for candidate in get_tree().get_nodes_in_group("interactables"):
		if not is_instance_valid(candidate) or not candidate.is_visible_in_tree():
			continue
		var distance: float = player.global_position.distance_to(candidate.global_position)
		var score: float = distance - candidate.get_interaction_priority() * 15.0
		if distance < 95.0 and score < nearest_score:
			nearest_score = score
			current_target = candidate
	if is_instance_valid(game):
		game.hud.show_prompt(current_target.get_prompt(player) if current_target else "")


func initialize() -> void:
	for candidate in get_tree().get_nodes_in_group("interactables"):
		if game.is_ancestor_of(candidate) and candidate.get_script() == preload("res://Scripts/Interaction/PrototypeAction.gd"):
			actions[str(candidate.name)] = candidate
