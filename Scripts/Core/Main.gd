extends Node2D
## 运行入口：组装九个系统、连接信号，不实现谜题和物品规则。
var busy: bool = false
@onready var player: CharacterBody2D = $Player
@onready var inventory: Node = $Player/Inventory
@onready var monster: CharacterBody2D = $Monster
@onready var hotel: Node2D = $Hotel
@onready var corpse_container: Node2D = $CorpseContainer
@onready var fade: ColorRect = $ScreenFade/Fade
@onready var hud: CanvasLayer = $HUD
@onready var loop: Node = $LoopController
@onready var world: Node = $Systems/World
@onready var interaction: Node = $Systems/Interaction
@onready var items: Node = $Systems/Items
@onready var crafting: Node = $Systems/Crafting
@onready var mechanisms: Node = $Systems/Mechanisms

func _ready() -> void:
	GameState.reset_run()
	for system in [player, monster, world, interaction, items, crafting, mechanisms, loop]:
		system.game = self
	for floor_node in hotel.get_children():
		floor_node.get_node("Background/FloorLabel").hide()
		for room in floor_node.get_node("Rooms").get_children():
			room.get_node("Background/RoomLabel").hide()
	interaction.initialize()
	items.initialize()
	mechanisms.initialize()
	hud.bind_game(self)
	inventory.inventory_changed.connect(_on_inventory_changed)
	GameState.world_flag_changed.connect(func(_key, _value): hud.refresh_objective())
	hud.refresh_inventory(inventory)
	loop.place_player_at_spawn()
	world.set_location(world.room403_bounds(), &"room403", "403 · 醒来的房间")
	monster.reset_monster()
	hud.notify("403 床边醒来。先拿布条；员工间有小刀和撬棍，清洁间有长杆。三楼工作台可合成长矛。", 9.0)

func _on_inventory_changed() -> void:
	hud.refresh_inventory(inventory)
	hud.refresh_objective()

func restart_run() -> void:
	if not busy:
		get_tree().reload_current_scene()
