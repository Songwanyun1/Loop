class_name HotelItemCatalog
extends RefCounted

const DEFINITIONS = {
	&"cloth_01": preload("res://Data/Items/Cloth.tres"),
	&"knife_01": preload("res://Data/Items/Knife.tres"),
	&"rod_01": preload("res://Data/Items/Rod.tres"),
	&"crowbar_01": preload("res://Data/Items/Crowbar.tres"),
	&"boundknife_01": preload("res://Data/Items/BoundKnife.tres"),
	&"spear_01": preload("res://Data/Items/Spear.tres"),
}
const RECIPES = {
	&"boundknife_01": [&"knife_01", &"cloth_01"],
	&"spear_01": [&"boundknife_01", &"rod_01"],
}

static func definition(id: StringName) -> HotelItemDefinition:
	return DEFINITIONS.get(id)

static func item_name(id: StringName) -> String:
	var data := definition(id)
	return data.display_name if data else "空"

static func is_large(id: StringName) -> bool:
	var data := definition(id)
	return data != null and data.large
