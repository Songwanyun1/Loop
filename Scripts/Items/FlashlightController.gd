extends Node2D

## 面朝方向的宽幅照明；世界遮罩在HUD之下，鼠标只操作界面。
@export_group("手持照明范围")
@export_range(200, 1200) var front_range: float = 660.0
@export_range(30, 400) var rear_range: float = 180.0
@export_range(120, 600) var half_height: float = 300.0
@export_range(-220, 100) var vertical_offset: float = -70.0
@export_range(0.05, 0.8) var edge_softness: float = 0.34
@export_group("亮度")
@export_range(0, 1) var darkness: float = 0.985
## 未持有或关闭时保留少量场景可见度，便于找到手电；不产生角色光环。
@export_range(0, 1) var unlit_darkness: float = 0.65
@export_range(0.2, 1) var pocket_scale: float = 0.78
var items: Node
var player: CharacterBody2D
var lamp: PointLight2D
var mode: StringName = &"off"
var direction: Vector2 = Vector2.RIGHT
var origin: Vector2
var visibility_canvas: CanvasLayer
var visibility_material: ShaderMaterial
var _texture_parameters: Vector3 = Vector3.INF

func configure(item_controller: Node, player_node: CharacterBody2D) -> void:
	items = item_controller
	player = player_node
	lamp = PointLight2D.new()
	lamp.energy = 0.8
	lamp.color = Color(1, 0.97, 0.84)
	add_child(lamp)
	visibility_canvas = CanvasLayer.new()
	visibility_canvas.name = "WorldVisibility"
	visibility_canvas.layer = 0
	add_child(visibility_canvas)
	var mask := ColorRect.new()
	visibility_canvas.add_child(mask)
	mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	visibility_material = ShaderMaterial.new()
	visibility_material.shader = preload("res://Art/Shaders/FlashlightVisibility.gdshader")
	mask.material = visibility_material
	items.changed.connect(update_light)
	update_light()

func _make_texture() -> void:
	var parameters := Vector3(front_range, rear_range, half_height)
	if parameters == _texture_parameters:
		return
	_texture_parameters = parameters
	var image := Image.create(512, 384, false, Image.FORMAT_RGBA8)
	var radius_x := (front_range + rear_range) * 0.5
	for x in range(512):
		for y in range(384):
			var normalized := Vector2((float(x) / 511.0 - 0.5) * 2, (float(y) / 383.0 - 0.5) * 2)
			var alpha := pow(maxf(0, 1.0 - normalized.length()), 0.8)
			image.set_pixel(x, y, Color(1, 1, 1, alpha))
	lamp.texture = ImageTexture.create_from_image(image)
	# 纹理比例与遮罩椭圆保持一致，避免仍残留旧窄锥形光束。
	lamp.scale = Vector2(radius_x / 256.0, half_height / 192.0)

func _process(_delta: float) -> void:
	if items != null:
		update_light()

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_flashlight") and not event.is_echo() and player.control_enabled:
		items.toggle_flashlight()
		get_viewport().set_input_as_handled()

func update_light() -> void:
	mode = &"off"
	for slot in range(4):
		var id: StringName = items.inventory.slots[slot]
		if id.is_empty() or not items.definition_for(id).flashlight or not items.instances[id].enabled:
			continue
		mode = &"hand" if slot in [1, 2] else &"pocket"
		break
	if player.is_hiding: mode = &"off"
	lamp.visible = mode != &"off"
	player.set_flashlight_pose(mode == &"hand")
	direction = Vector2(player.facing_direction, 0)
	origin = player.get_flashlight_origin(mode == &"hand")
	global_position = origin
	rotation = direction.angle()
	_make_texture()
	var ratio := pocket_scale if mode == &"pocket" else 1.0
	lamp.scale = Vector2((front_range + rear_range) * 0.5 / 256.0, half_height / 192.0) * ratio
	# 用位置而不是180度旋转翻转上下偏移，使左右照明高度保持相同。
	lamp.global_position = origin + Vector2(direction.x * (front_range - rear_range) * 0.5 * ratio, vertical_offset * ratio)
	lamp.energy = 0.55 if mode == &"pocket" else 0.8
	var canvas := get_viewport().get_canvas_transform()
	visibility_material.set_shader_parameter("light_origin", canvas * origin)
	visibility_material.set_shader_parameter("viewport_size", get_viewport_rect().size)
	visibility_material.set_shader_parameter("canvas_scale", canvas.x.length())
	visibility_material.set_shader_parameter("facing", direction.x)
	visibility_material.set_shader_parameter("front_range", front_range * ratio)
	visibility_material.set_shader_parameter("rear_range", rear_range * ratio)
	visibility_material.set_shader_parameter("half_height", half_height * ratio)
	visibility_material.set_shader_parameter("vertical_offset", vertical_offset * ratio)
	visibility_material.set_shader_parameter("edge_softness", edge_softness)
	visibility_material.set_shader_parameter("darkness", darkness)
	visibility_material.set_shader_parameter("unlit_darkness", unlit_darkness)
	visibility_material.set_shader_parameter("light_on", mode != &"off")
	# 猫眼已有独立视野；遮罩只影响主场景，不覆盖其界面与UI。
	queue_redraw()

func _draw() -> void:
	if mode != &"off":
		draw_rect(Rect2(-9, -4, 20, 8), Color(0.7, 0.67, 0.5))
		draw_line(Vector2(11, -4), Vector2(11, 4), Color(1, 0.97, 0.7), 3)

