extends Node
## mechanisms 系统；由 Main 注入运行时依赖。
var game: Node
@export var safe_duration: float = 60.0
var won: bool = false
var safe_time: float = 0.0
var exit_progress: float = 0.0
var exit_working: bool = false
var exit_action: HotelInteractable
var trap_action: HotelInteractable

func distract_monster(radio: Node) -> void:
	if safe_time > 0.0:
		game.hud.notify("怪物暂时退场。抓紧安全时间去二楼。")
		return
	if radio.persistent_id == &"radio3":
		game.monster.lure_to_trap()
		game.hud.notify("收音机响起。怪物将从三楼右侧楼梯冲来，矛尖必须朝向它！", 7.0)
	else:
		game.monster.distraction_x = radio.global_position.x
		game.monster.distraction_left = 8.0
		game.hud.notify("怪物被四楼左侧的收音机吸引。")

func install_spear(_trap: Node) -> void:
	if GameState.get_flag(&"spear_installed"):
		game.hud.notify("长矛仍在底座上。去左侧开收音机即可再次引诱怪物。")
		return
	if not game.inventory.has_item(&"spear_01"):
		game.hud.notify("需要长矛。员工间小刀＋403 布条 → 绑刀；再加清洁间长杆，在三楼工作台合成。", 8.0)
		return
	game.inventory.remove_item(&"spear_01")
	GameState.item_locations[&"spear_01"] = {"owner": "installed"}
	GameState.set_flag(&"spear_installed", true)
	trap_action.get_node("Spear").show()
	game.hud.notify("长矛已固定，矛尖朝右。到左侧收音机引诱怪物冲来！")

func on_trap_body_entered(body: Node) -> void:
	if body == game.monster:
		check_spear_hit(body.global_position.x + 1.0, body.global_position.x)

func check_spear_hit(old_x: float, new_x: float) -> bool:
	if not GameState.get_flag(&"spear_installed") or game.monster.current_state != game.monster.State.CHARGE or game.monster.current_zone != &"floor3":
		return false
	var point: float = trap_action.global_position.x
	if old_x >= point and new_x <= point and game.monster.direction < 0.0:
		safe_time = safe_duration
		game.monster.current_state = game.monster.State.IMPALED
		game.monster.hide()
		game.monster.charge_pending = false
		game.hud.notify("冲锋被长矛截住！获得 %.0f 秒安全时间。拿撬棍去二楼！" % safe_duration, 8.0)
		game.hud.refresh_objective()
		return true
	return false

func try_exit() -> void:
	if not game.inventory.has_item(&"crowbar_01"):
		game.hud.notify("需要员工间的撬棍。它也可能在地上或尸体里。")
		return
	if safe_time <= 0.0:
		game.hud.notify("没有安全时间。先装好长矛，用三楼收音机引诱怪物冲锋。")
		return
	exit_working = true

func _process(delta: float) -> void:
	if game.busy or won or game.hud.menu_open:
		return
	if safe_time > 0.0:
		safe_time = maxf(0.0, safe_time - delta)
		game.hud.refresh_objective()
		if safe_time == 0.0:
			game.monster.reset_monster()
			game.hud.notify("安全窗口结束，怪物回来了。底座上的长矛还在，可以再次使用收音机。", 7.0)
	if not exit_working:
		return
	if safe_time <= 0.0 or not game.inventory.has_item(&"crowbar_01") or not Input.is_physical_key_pressed(KEY_E) or game.player.global_position.distance_to(exit_action.global_position) > 95.0:
		exit_working = false
		exit_progress = 0.0
		game.hud.show_exit_progress(0.0, false)
		return
	advance_exit(delta)

func advance_exit(delta: float) -> void:
	exit_progress = minf(exit_progress + delta, 3.0)
	game.hud.show_exit_progress(exit_progress / 3.0, true)
	if exit_progress >= 3.0:
		finish_prototype()

func finish_prototype() -> void:
	won = true
	game.player.input_locked = true
	game.hud.show_ending(GameState.loop_count)

func initialize() -> void:
	exit_action = game.interaction.actions["Exit"]
	trap_action = game.interaction.actions["SpearTrap"]
	trap_action.get_node("Trigger").body_entered.connect(on_trap_body_entered)

func reset_temporary() -> void:
	safe_time = 0.0
	exit_working = false
	exit_progress = 0.0
	game.hud.show_exit_progress(0.0, false)
