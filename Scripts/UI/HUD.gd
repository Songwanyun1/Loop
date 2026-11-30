extends CanvasLayer
@onready var interaction_prompt: Label = $InteractionPrompt
var notice_time: float = 0.0
var selected_slot: int = 0
var pending_slot: int = -1
var game: Node
var menu_open: bool = false

func _ready() -> void:
	$PrototypeNote.text = "A/D 移动 · Shift 跑 · E 交互 · Q 放下选中物品 · 1~4 选择格子 · R 重开"
	$PrototypeNote.add_theme_font_size_override("font_size", 17)

func bind_game(owner_game: Node) -> void:
	game = owner_game
	for index in range(4):
		var button: Button = $InventorySlots.get_child(index)
		button.disabled = false
		button.mouse_filter = Control.MOUSE_FILTER_STOP
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(select_inventory_slot.bind(index))
		var corpse_button: Button = $Menu/CorpseItems.get_child(index)
		corpse_button.focus_mode = Control.FOCUS_NONE
		corpse_button.pressed.connect(func(): game.loop.take_corpse_item(index))
	$Menu/Deposit.pressed.connect(func(): game.loop.deposit_corpse_item())
	$Menu/Close.pressed.connect(func(): game.hud.close_menu())
	$Menu/Recipes/BoundKnife.pressed.connect(func(): game.crafting.craft_item(&"boundknife_01"))
	$Menu/Recipes/Spear.pressed.connect(func(): game.crafting.craft_item(&"spear_01"))

func _process(delta: float) -> void:
	notice_time = maxf(0.0, notice_time - delta)
	$Notice.visible = notice_time > 0.0

func select_inventory_slot(index: int) -> void:
	selected_slot = index
	var inventory: Node = game.inventory
	if pending_slot >= 0 and pending_slot != index:
		if not inventory.move_slot(pending_slot, index):
			notify("大件固定占双手，不能放进口袋；小件可在空格或其他小件间交换。")
		pending_slot = -1
	else:
		pending_slot = index if inventory.slots[index] != &"" else -1
	refresh_inventory(inventory)

func show_prompt(text: String) -> void:
	interaction_prompt.text = text
	interaction_prompt.visible = not text.is_empty()

func notify(text: String, seconds: float = 5.0) -> void:
	$Notice.text = text
	notice_time = seconds

func refresh_inventory(inventory: Node) -> void:
	var names := ["左手", "右手", "口袋 A", "口袋 B"]
	for index in range(4):
		var button: Button = $InventorySlots.get_child(index)
		var item_id: StringName = inventory.slots[index]
		button.text = "%d %s%s\n%s" % [index + 1, names[index], " ◀" if index == selected_slot else "", HotelItemCatalog.item_name(item_id)]
		button.modulate = Color("#e7c38a") if index == selected_slot else Color.WHITE

func set_objective(text: String) -> void:
	$Objective.text = text

func refresh_corpse(corpse: Node) -> void:
	$Menu/CorpseItems.show()
	$Menu/Deposit.show()
	$Menu/Recipes.hide()
	for index in range(4):
		var button: Button = $Menu/CorpseItems.get_child(index)
		button.disabled = index >= corpse.item_ids.size()
		button.text = "空" if button.disabled else "取回 " + HotelItemCatalog.item_name(corpse.item_ids[index])

func refresh_recipes() -> void:
	$Menu/CorpseItems.hide()
	$Menu/Deposit.hide()
	$Menu/Recipes.show()

func open_menu(title: String) -> void:
	menu_open = true
	game.player.input_locked = true
	$Menu.show()
	$Menu/Title.text = title
	show_prompt("")

func close_menu() -> void:
	menu_open = false
	game.loop.active_corpse = null
	game.crafting.active_workbench = null
	$Menu.hide()
	game.player.input_locked = game.busy or game.mechanisms.won
	game.monster.protect_entry()

func refresh_objective() -> void:
	var goal := "403 拿布条；员工间拿小刀；清洁间拿长杆 → 三楼工作台"
	if GameState.get_flag(&"spear_installed"):
		goal = "长矛已安装 · 三楼左侧收音机引诱冲锋 → 带撬棍去二楼"
	if game.mechanisms.safe_time > 0.0:
		goal = "安全窗口 %.0f 秒 · 带员工间的撬棍去二楼，按住 E 撬门" % ceilf(game.mechanisms.safe_time)
	set_objective("%s | 循环 %d | %s" % [game.world.location_title, GameState.loop_count, goal])

func show_exit_progress(fraction: float, showing: bool) -> void:
	$InteractionProgress.visible = showing
	$InteractionProgress.value = fraction * 100.0

func show_ending(loop_number: int) -> void:
	show_exit_progress(0.0, false)
	show_prompt("")
	$Ending.show()
	$Ending/Text.text = "门终于开了。\n\n门后的你，早已等了很久。\nBP 机上只有一句话：\n「这是第 %d 次。」\n\n你用长矛改变了这一轮的结局。\n按 R 重新开始。" % loop_number

func set_test_status(text: String) -> void:
	$TestStatus.text = text
