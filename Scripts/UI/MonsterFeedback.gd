extends CanvasLayer

## 轮廓层在世界遮罩上方、HUD下方；仅追逐且同区域背后显示。
var controller: Node
var painter: Control
var hint: Label
func configure(owner_controller: Node) -> void:
	controller = owner_controller
	layer = 2
	var node := Control.new()
	node.set_script(preload("res://Scripts/UI/MonsterSilhouette.gd"))
	node.controller = controller
	add_child(node)
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	painter = node
	hint = Label.new()
	add_child(hint)
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint.offset_left = -320
	hint.offset_right = 320
	hint.offset_top = -180
	hint.offset_bottom = -130
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 22)
	hint.modulate = Color("cfbfa0")
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(_delta: float) -> void:
	painter.queue_redraw()
	hint.text = ""
	if controller.player.is_hiding:
		hint.text = "衣柜内 · E / Esc 离开"
	elif controller.record.get("mode") == "grab":
		hint.text = ""
	hint.visible = not get_tree().paused and not controller.loop.busy
