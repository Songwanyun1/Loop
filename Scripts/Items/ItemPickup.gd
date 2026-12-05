extends HotelInteractable

## 系统 4：世界表现和交互入口；实例归属转移由 Items 执行。
@export var instance_id: StringName
@export var type_id: StringName
var items: Node
var tint: Color = Color(0.45, 0.8, 0.75)
var large: bool = false

func configure(controller: Node) -> void:
	items = controller
	var definition: HotelItemDefinition = items.catalog.get_definition(type_id)
	display_name = definition.display_name
	action_text = "调查" if not definition.portable else ("收集" if definition.record_only or definition.evidence else "拾取")
	tint = definition.tint
	large = definition.two_handed
	$Label.text = display_name
	$Sprite2D.texture = definition.world_texture
	if definition.world_texture != null:
		var image_size: Vector2 = definition.world_texture.get_size()
		var bounds := Vector2(92, 110) if large else Vector2(64, 48)
		var ratio: float = minf(bounds.x / image_size.x, bounds.y / image_size.y)
		$Sprite2D.scale = Vector2.ONE * ratio
		$Sprite2D.position.y = -image_size.y * ratio / 2.0
	var room := get_parent().get_parent()
	if room is HotelRoom and room.reference_layout:
		$Label.visible = selected
	queue_redraw()

func set_selected(value: bool) -> void:
	super.set_selected(value)
	if is_instance_valid(items) and items.world.current_room.reference_layout:
		$Label.visible = value

func interact(controller: Node) -> bool:
	if items == null:
		return false
	if not items.definition_for(instance_id).portable:
		return controller.item_use.begin_fixture(self)
	return items.pick_up(self, controller)

func is_available(player: CharacterBody2D) -> bool:
	return visible and super.is_available(player)

func _draw() -> void:
	if has_node("Sprite2D") and $Sprite2D.texture != null:
		return
	var width := 52.0 if large else 28.0
	draw_rect(Rect2(-width / 2, -25, width, 25), tint.darkened(0.6))
	draw_rect(Rect2(-width / 2, -25, width, 25), tint, false, 2)
	draw_line(Vector2(-6, -30), Vector2(6, -30), tint, 3)
