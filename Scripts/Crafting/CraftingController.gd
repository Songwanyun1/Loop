extends Node

## 系统5：配方与条件判定；归属提交交给Items，界面交给UI。
@export var recipe_book: HotelRecipeBook = preload("res://Data/RecipeBook.tres")
var recipes: Dictionary = {}
var errors: PackedStringArray = []
var items: Node
var loop: Node
var window: CanvasLayer
var last_product: StringName
var _committing: bool = false

func configure(main: Node) -> void:
	items = main.get_node("ItemWorldController")
	loop = main.get_node("LoopController")
	reload_recipes()
	window = preload("res://Scenes/UI/CraftingWindow.tscn").instantiate()
	main.add_child(window)
	window.configure(self)

func reload_recipes() -> void:
	recipes.clear()
	errors = items.catalog.errors.duplicate()
	if recipe_book == null:
		errors.append("未配置配方目录")
		return
	for recipe in recipe_book.recipes:
		if recipe == null:
			errors.append("配方目录有空条目")
			continue
		if not recipe.enabled:
			continue
		var reason := configuration_error(recipe)
		if not reason.is_empty():
			errors.append("%s：%s" % [recipe.recipe_id, reason])
		elif recipes.has(recipe.recipe_id):
			errors.append("重复配方ID：%s" % recipe.recipe_id)
		else:
			recipes[recipe.recipe_id] = recipe

func configuration_error(recipe: HotelRecipeDefinition) -> String:
	if recipe.recipe_id.is_empty() or recipe.product == null or recipe.ingredients.is_empty():
		return "缺少ID、产物或材料"
	var product := recipe.product
	if items.catalog.get_definition(product.type_id) != product:
		return "产物未登记到物品目录或引用不一致"
	if not product.portable or product.record_only or product.evidence or product.return_to_403:
		return "产物必须是可携带类型，不支持每轮回403类型"
	if recipe.ground_range <= 0:
		return "材料范围无效"
	for ingredient in recipe.ingredients:
		if ingredient == null or ingredient.item == null or ingredient.quantity < 1:
			return "材料为空或数量无效"
		var definition := ingredient.item
		if items.catalog.get_definition(definition.type_id) != definition:
			return "材料未登记到物品目录或引用不一致"
		if not definition.portable or definition.record_only or definition.evidence or definition.return_to_403:
			return "记录、固定物或每轮回403物品不能作为材料"
	return ""

func available_materials(recipe: HotelRecipeDefinition) -> Array:
	var result: Array = []
	var nearby: Array = []
	var room = items.world.current_room
	for id in items.instances:
		var record: Dictionary = items.instances[id]
		if record.owner == &"inventory":
			result.append(id)
		elif record.owner == &"world" and record.room_id == room.room_id:
			if room.to_global(record.position).distance_to(items.player.global_position) <= recipe.ground_range:
				nearby.append(id)
	# 优先使用随身材料，消耗腾出的槽位可直接容纳成品。
	result.append_array(nearby)
	return result

func plan(recipe: HotelRecipeDefinition) -> Dictionary:
	var invalid := configuration_error(recipe)
	if not invalid.is_empty():
		return {"error": invalid}
	var needs := {}
	for ingredient in recipe.ingredients:
		var type_id := ingredient.item.type_id
		needs[type_id] = int(needs.get(type_id, 0)) + ingredient.quantity
	var selected: Array = []
	for id in available_materials(recipe):
		var type_id: StringName = items.instances[id].type_id
		if int(needs.get(type_id, 0)) <= 0:
			continue
		selected.append(id)
		needs[type_id] -= 1
	for type_id in needs:
		if needs[type_id] > 0:
			return {"error": "缺少可用材料：%s ×%d" % [items.catalog.get_definition(type_id).display_name, needs[type_id]]}
	if not recipe.output_to_ground:
		var after: Array = items.inventory.slots.duplicate()
		for i in range(4):
			if selected.has(after[i]):
				after[i] = &""
		if recipe.product.two_handed:
			if items.player.injury_level >= 2 or not after[1].is_empty() or not after[2].is_empty():
				return {"error": "产物需要可用的双手空间"}
		elif not (after[0].is_empty() or after[1].is_empty() or after[3].is_empty() or (items.player.injury_level < 2 and after[2].is_empty())):
			return {"error": "没有空间放入成品"}
	return {"error": "", "materials": selected}

func craft(recipe_id: StringName) -> String:
	if _committing or not window.opened or loop.busy or items.world.transitioning or items.player.dead:
		return "当前不能制作"
	if not errors.is_empty():
		return "请先修正配方配置：" + errors[0]
	if not recipes.has(recipe_id):
		return "配方不存在或未启用"
	var recipe: HotelRecipeDefinition = recipes[recipe_id]
	var prepared := plan(recipe)
	if not prepared.error.is_empty():
		return prepared.error
	_committing = true
	last_product = items.create_crafted_item(recipe.product.type_id, prepared.materials, recipe.output_to_ground)
	_committing = false
	if last_product.is_empty():
		return "制作未完成，材料已保留"
	loop.queue_autosave()
	return ""
