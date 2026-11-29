extends CanvasLayer

@onready var interaction_prompt: Label = $InteractionPrompt
var notice_time: float = 0.0

func _ready() -> void:
	$PrototypeNote.text = "403 循环原型 · A/D 或方向键移动 · Shift 奔跑 · E 交互 · Q 放下撬棍 · R 重开整局"
	$PrototypeNote.add_theme_font_size_override("font_size", 18)
	for button in $InventorySlots.get_children():
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	notice_time = maxf(0.0, notice_time - delta)
	$Notice.visible = notice_time > 0.0

func show_prompt(text: String) -> void:
	interaction_prompt.text = text
	interaction_prompt.visible = not text.is_empty()

func notify(text: String, seconds: float = 5.0) -> void:
	$Notice.text = text
	notice_time = seconds

func refresh_inventory(inventory: Node) -> void:
	var names := ["左手", "右手", "口袋 A", "口袋 B"]
	for index in range(4):
		$InventorySlots.get_child(index).text = names[index] + ("\n撬棍" if inventory.slots[index] != &"" else "\n空")

func set_objective(text: String) -> void:
	$Objective.text = text
