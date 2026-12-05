class_name HotelRecipeIngredient
extends Resource

## 拖入原材料的物品.tres资源。
@export var item: HotelItemDefinition
## 需要的独立实例数；材料不堆叠。
@export_range(1, 99) var quantity: int = 1
