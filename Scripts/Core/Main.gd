extends Node2D

## 启动入口（不计入九系统）：装配当前需要的节点、传递依赖并连接信号。
## 装配玩家、World、Interaction、Items、手电与独立界面；不承载具体玩法规则。

const PlayerController = preload("res://Scripts/Player/Player.gd")
@export var persistence_enabled: bool = true
@export var save_path: String = "user://savegame.json"
@export var crafting_book: HotelRecipeBook = preload("res://Data/RecipeBook.tres")
## 仅用于独立系统回归场景；正常游戏启用主线。
@export var mechanisms_enabled: bool = true
@export var mainline_definition: HotelMainlineDefinition = preload("res://Data/Puzzles/Mainline.tres")
@export var monster_enabled: bool = true
@export var monster_definition: HotelMonsterDefinition = preload("res://Data/Monster/Default.tres")
var room_preview: bool = false

@onready var player: PlayerController = $Player


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--preview-room="):
			var id := StringName(argument.trim_prefix("--preview-room="))
			if $WorldController.room_catalog.rooms.has(id):
				room_preview = true
				persistence_enabled = false
				save_path = "user://room-preview.json"
				monster_enabled = false
				$WorldController.initial_room_id = id
	var state := get_node("/root/GameState")
	if not state.loop_initialized:
		state.start_new_run()
	$HUD.bind_player(player)
	$WorldController.configure($Hotel, player, $HUD)
	$InteractionController.configure($WorldController, player, $HUD)
	$ItemWorldController.configure($WorldController, player, $HUD, $Inventory)
	$WorldController.items = $ItemWorldController
	$InventoryWindow.configure($ItemWorldController, $InteractionController)
	$FlashlightController.configure($ItemWorldController, player)
	var use_controller := Node.new()
	use_controller.set_script(preload("res://Scripts/Items/ItemUseController.gd"))
	use_controller.name = "ItemUseController"
	add_child(use_controller)
	use_controller.configure($ItemWorldController, $InteractionController)
	$InteractionController.item_use = use_controller
	var effects := Node2D.new()
	effects.set_script(preload("res://Scripts/Items/ItemEffects.gd"))
	effects.name = "ItemEffects"
	add_child(effects)
	effects.configure($ItemWorldController, use_controller)
	var loop := Node.new()
	loop.name = "LoopController"
	loop.set_script(preload("res://Scripts/Loop/LoopController.gd"))
	add_child(loop)
	loop.configure(self, persistence_enabled, save_path)
	var crafting := Node.new()
	crafting.name = "CraftingController"
	crafting.set_script(preload("res://Scripts/Crafting/CraftingController.gd"))
	crafting.recipe_book = crafting_book
	add_child(crafting)
	crafting.configure(self)
	if mechanisms_enabled:
		var mainline := preload("res://Scripts/Mechanisms/MainlineController.gd").new()
		mainline.name = "MainlineController"
		mainline.definition = mainline_definition
		add_child(mainline)
		mainline.configure(self)
	if monster_enabled:
		var monsters := preload("res://Scripts/Monster/MonsterController.gd").new()
		monsters.name = "MonsterController"
		monsters.definition = monster_definition
		add_child(monsters)
		monsters.configure(self)

	var feedback := preload("res://Scripts/Audio/FeedbackAudio.gd").new()
	feedback.name = "FeedbackAudio"
	add_child(feedback)
	feedback.configure(self)
