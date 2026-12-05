extends Node2D

## 物品的临时使用表现和贴图入口；不实现怪物AI或机关正确性。
var items: Node
var use_controller: Node
var flashes: Array[Dictionary] = []
var _glass_contacts: Dictionary = {}
var left_hand: Sprite2D
var right_hand: Sprite2D

func configure(controller: Node, uses: Node) -> void:
	items = controller
	use_controller = uses
	left_hand = Sprite2D.new()
	right_hand = Sprite2D.new()
	add_child(left_hand)
	add_child(right_hand)
	use_controller.effect_requested.connect(_on_effect)

func _on_effect(kind: StringName, context: Dictionary) -> void:
	if kind in [&"melee", &"spray", &"flame"]:
		var flash := context.duplicate(true)
		flash["kind"] = kind
		flash["remaining"] = 0.35
		flashes.append(flash)

func _process(delta: float) -> void:
	if items == null:
		return
	for flash in flashes:
		flash.remaining -= delta
	flashes = flashes.filter(func(flash): return flash.remaining > 0)
	var player: CharacterBody2D = items.player
	for index in [1, 2]:
		var sprite := left_hand if index == 1 else right_hand
		var id: StringName = items.inventory.slots[index]
		sprite.texture = items.definition_for(id).hand_texture if not id.is_empty() else null
		if sprite.texture != null:
			var image_size: Vector2 = sprite.texture.get_size()
			var bounds := Vector2(58, 64) if items.definition_for(id).two_handed else Vector2(40, 26)
			sprite.scale = Vector2.ONE * minf(bounds.x / image_size.x, bounds.y / image_size.y)
		sprite.visible = not player.is_hiding and (index == 1 or id != items.inventory.slots[1])
		sprite.global_position = player.global_position + Vector2(player.facing_direction * 18, -32 + (index - 1) * 8)
		sprite.flip_h = player.facing_direction < 0
	queue_redraw()

func _physics_process(_delta: float) -> void:
	if items == null:
		return
	var contacts: Dictionary = {}
	for index in range(items.state.item_effects.size()):
		var effect: Dictionary = items.state.item_effects[index]
		if effect.kind != &"glass" or effect.room_id != items.world.current_room.room_id:
			continue
		if items.player.global_position.distance_to(effect.position) < 24:
			contacts[index] = true
			if not _glass_contacts.has(index):
				items.player.apply_injury(1, &"glass")
	_glass_contacts = contacts

func _draw() -> void:
	if items == null:
		return
	var room_id: StringName = items.world.current_room.room_id
	for effect in items.state.item_effects:
		if effect.room_id != room_id:
			continue
		if effect.kind == &"bottle_flight":
			var ratio: float = 1 - maxf(0, effect.flight_left) / 0.45
			var point: Vector2 = effect.position.lerp(effect.landing, ratio) + Vector2(0, -35 - sin(ratio * PI) * 75)
			draw_circle(point, 6, Color(0.6, 0.8, 0.65))
		elif effect.kind == &"glass":
			for x in [-14, -4, 8, 17]:
				var point: Vector2 = effect.position + Vector2(x, -2)
				draw_line(point, point + Vector2(5, -5), Color(0.65, 0.8, 0.8), 2)
	for flash in flashes:
		if flash.room_id != room_id:
			continue
		var point: Vector2 = flash.position + Vector2(0, -34)
		var direction: Vector2 = flash.direction
		if flash.kind == &"melee":
			draw_arc(point, 48, direction.angle() - 0.7, direction.angle() + 0.7, 16, Color(0.8, 0.8, 0.7), 3)
		else:
			var color := Color(0.9, 0.55, 0.2, 0.5) if flash.kind == &"flame" else Color(0.8, 0.9, 0.9, 0.4)
			draw_colored_polygon(PackedVector2Array([point, point + direction * 180 + Vector2(0, -50), point + direction * 180 + Vector2(0, 50)]), color)
