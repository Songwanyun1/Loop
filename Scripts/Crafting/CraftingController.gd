extends Node
## crafting 系统；由 Main 注入运行时依赖。
var game: Node
var active_workbench: Node

func open_workbench(bench: Node) -> void:
	active_workbench = bench
	game.loop.active_corpse = null
	game.hud.open_menu("工作台 · 自动将背包材料放上台面，合成后取回成品")
	game.hud.refresh_recipes()

func craft_item(product: StringName) -> void:
	if not game.hud.menu_open or not is_instance_valid(active_workbench):
		return
	if craft(game.inventory, product):
		game.hud.notify("合成了 %s。合成品遗失时会返回工作台，原材料不会重复刷新。" % HotelItemCatalog.item_name(product))
	else:
		game.hud.notify("材料不足或双手不能放下成品；把占手的撬棍放在工作台旁再试。")
	game.hud.refresh_recipes()

func craft(inventory: Node, product: StringName) -> bool:
	if not HotelItemCatalog.RECIPES.has(product):
		return false
	var next: Array[StringName] = inventory.slots.duplicate()
	for ingredient in HotelItemCatalog.RECIPES[product]:
		if not next.has(ingredient):
			return false
		for index in range(4):
			if next[index] == ingredient:
				next[index] = &""
	var output: Array[StringName] = inventory.layout_with_item(next, product)
	if output.is_empty():
		return false
	# 先完整验证，之后原子提交；不允许先消耗材料再发现无法放下成品。
	for ingredient in HotelItemCatalog.RECIPES[product]:
		GameState.item_locations[ingredient] = {"owner": "consumed", "product": product}
	GameState.item_locations[product] = {"owner": "player"}
	inventory.slots = output
	inventory.inventory_changed.emit()
	return true

