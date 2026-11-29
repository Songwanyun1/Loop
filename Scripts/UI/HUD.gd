extends CanvasLayer

@onready var interaction_prompt: Label = $InteractionPrompt


func show_prompt(text: String) -> void:
	interaction_prompt.text = text
	interaction_prompt.visible = not text.is_empty()
