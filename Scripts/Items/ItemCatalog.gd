class_name HotelItemCatalog
extends RefCounted

## 静态资源目录可在检查器扩展，不再修改脚本清单。
var definitions: Dictionary = {}
var errors: PackedStringArray = []

func _init(library: HotelItemLibrary = preload("res://Data/ItemLibrary.tres")) -> void:
	for definition in library.items:
		if definition == null or definition.type_id.is_empty() or definition.display_name.is_empty():
			errors.append("物品定义缺少类型ID或名称")
		elif definitions.has(definition.type_id):
			errors.append("重复物品类型ID：%s" % definition.type_id)
		else:
			definitions[definition.type_id] = definition

func get_definition(id: StringName) -> HotelItemDefinition:
	return definitions.get(id)
