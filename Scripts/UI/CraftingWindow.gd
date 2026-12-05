extends CanvasLayer

## 系统5图形界面；材料图卡由Resource生成，业务判定交给Crafting。
const Card = preload("res://Scripts/UI/CraftingCard.gd")
const GROUND = preload("res://Art/UI/Crafting/ground.svg")
const POCKET = preload("res://Art/UI/Crafting/pocket.svg")
@export var card_scene: PackedScene = preload("res://Scenes/UI/Widgets/CraftingCard.tscn")
@export var list_button_scene: PackedScene = preload("res://Scenes/UI/Widgets/ListButton.tscn")
var crafting: Node
var opened: bool = false
var selected: StringName
var screen: Control
var list: VBoxContainer
var title: Label
var message: Label
var make_button: Button
var equation: HBoxContainer
var conditions: HBoxContainer
var _restore_control: bool
var _was_paused: bool


func _label(text: String, size: int, parent: Node) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color("e1ddcc"))
	parent.add_child(label)
	return label

func _picture(texture: Texture2D, size: Vector2, parent: Node) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = texture
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = size
	parent.add_child(picture)
	return picture

func configure(controller: Node) -> void:
	crafting = controller
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 18
	screen = %Screen
	list = %List
	title = %Title
	message = %Message
	make_button = %MakeButton
	equation = %Equation
	conditions = %Conditions
	%Close.pressed.connect(close_window)
	%Arrange.pressed.connect(arrange_inventory)
	make_button.pressed.connect(make_selected)
	screen.hide()
	crafting.items.changed.connect(func():
		if opened:
			refresh_details.call_deferred())

func _button(text: String, parent: Node, callback: Callable) -> Button:
	var button := list_button_scene.instantiate() as Button
	button.text = text
	parent.add_child(button)
	button.pressed.connect(callback)
	return button

func open_window() -> bool:
	var loop = crafting.loop
	if opened or get_tree().paused or loop.busy or loop.world.transitioning or loop.bag.opened or loop.bag.dragging or loop.interaction.reading or loop.interaction.modal_open or not loop.player.control_enabled:
		return false
	_restore_control = loop.player.control_enabled
	_was_paused = get_tree().paused
	loop.interaction.item_use.cancel()
	loop.player.set_control_enabled(false)
	loop.interaction.modal_open = true
	loop.interaction.refresh_targets()
	get_tree().paused = true
	opened = true
	AudioManager.play_cue(&"ui_open")
	crafting.reload_recipes()
	_clear(list)
	for id in crafting.recipes:
		var recipe: HotelRecipeDefinition = crafting.recipes[id]
		var button := _button(recipe.product.display_name, list, select_recipe.bind(id))
		button.set_meta("recipe_id", id)
		button.custom_minimum_size.y = 66
		button.icon = Card.item_texture(recipe.product)
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", 44)
		button.add_theme_constant_override("h_separation", 12)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if not crafting.recipes.has(selected):
		selected = crafting.recipes.keys()[0] if not crafting.recipes.is_empty() else &""
	refresh_details()
	screen.show()
	_focus_selected()
	return true

func _clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func select_recipe(id: StringName) -> void:
	selected = id
	refresh_details()
	_focus_selected()

func _focus_selected() -> void:
	for button in list.get_children():
		if button.get_meta("recipe_id") == selected:
			button.grab_focus()
			return

func _symbol(text: String) -> void:
	var symbol := _label(text, 30, equation)
	symbol.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	symbol.add_theme_color_override("font_color", Color("a4ac91"))

func _condition_group(caption: String) -> HBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	conditions.add_child(column)
	var label := _label(caption, 16, column)
	label.add_theme_color_override("font_color", Color("a7af99"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	column.add_child(row)
	return row

func _condition(icon: Texture2D, caption: String, help: String, width: float = 150, parent: Node = null) -> HBoxContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(width, 76)
	panel.tooltip_text = help
	(parent if parent != null else conditions).add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)
	_picture(icon, Vector2(40, 44), row)
	var label := _label(caption, 17, row)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return row

func refresh_details() -> void:
	if not opened:
		return
	_clear(equation)
	_clear(conditions)
	if not crafting.errors.is_empty():
		title.text = "配置需要修正"
		message.text = "配置错误（悬停查看）"
		message.tooltip_text = "\n".join(crafting.errors)
		make_button.disabled = true
		return
	if not crafting.recipes.has(selected):
		title.text = "暂无可用配方"
		message.text = ""
		make_button.disabled = true
		return
	var recipe: HotelRecipeDefinition = crafting.recipes[selected]
	for button in list.get_children():
		var chosen: bool = button.get_meta("recipe_id") == selected
		button.theme_type_variation = "SelectedButton" if chosen else ""
	title.text = recipe.product.display_name
	title.tooltip_text = recipe.product.description
	# 相同材料多行合并为一张图卡，与业务层数量合计一致。
	var required := {}
	for ingredient in recipe.ingredients:
		var id := ingredient.item.type_id
		if not required.has(id):
			required[id] = {"item": ingredient.item, "quantity": 0}
		required[id].quantity += ingredient.quantity
	var available: Array = crafting.available_materials(recipe)
	var first := true
	for type_id in required:
		if not first:
			_symbol("+")
		first = false
		var count := 0
		for id in available:
			if crafting.items.instances[id].type_id == type_id:
				count += 1
		var needed: int = required[type_id].quantity
		var card := card_scene.instantiate()
		equation.add_child(card)
		card.display_item(required[type_id].item, "%d / %d" % [count, needed], count >= needed)
		card.quantity.tooltip_text = "可用数量 / 所需数量"
	_symbol("→")
	var product := card_scene.instantiate()
	equation.add_child(product)
	product.display_item(recipe.product, "× 1", true, true)
	_condition(POCKET, "随身 + 脚边", "两手、口袋和当前房间脚边的材料合计；不要求腾空双手", 230, _condition_group("材料来源"))
	_condition(GROUND if recipe.output_to_ground else POCKET, "脚边" if recipe.output_to_ground else "随身", "成品放在脚边" if recipe.output_to_ground else "成品放入随身空位", 120, _condition_group("成品位置"))
	var prepared: Dictionary = crafting.plan(recipe)
	message.text = "✓ 可以制作" if prepared.error.is_empty() else prepared.error
	message.tooltip_text = message.text
	message.add_theme_color_override("font_color", Color("acc69d") if prepared.error.is_empty() else Color("ddad91"))
	make_button.disabled = not prepared.error.is_empty()

func make_selected() -> void:
	var error: String = crafting.craft(selected)
	AudioManager.play_cue(&"success" if error.is_empty() else &"error")
	refresh_details()
	message.text = "✓ 制作完成" if error.is_empty() else error

func close_window() -> void:
	if not opened:
		return
	opened = false
	AudioManager.play_cue(&"ui_close")
	screen.hide()
	crafting.loop.interaction.modal_open = false
	get_tree().paused = _was_paused
	crafting.loop.player.set_control_enabled(_restore_control)
	crafting.loop.interaction.refresh_targets()

func arrange_inventory() -> void:
	close_window()
	crafting.loop.bag.open_inventory()

func _input(event: InputEvent) -> void:
	if not opened or not event is InputEventKey:
		return
	if not event.is_echo():
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("crafting"):
			close_window()
		elif event.is_action_pressed("inventory"):
			arrange_inventory()
	if event.is_action("ui_accept") or event.is_action("ui_up") or event.is_action("ui_down") or event.is_action("ui_left") or event.is_action("ui_right"):
		return
	get_viewport().set_input_as_handled()

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("crafting") and not event.is_echo():
		open_window()
		get_viewport().set_input_as_handled()
