class_name HotelItemLibrary
extends Resource

## 编辑器资源引用保证新增物品进入导出包。
## 在Data/ItemLibrary.tres的items数组增加元素，再拖入新物品.tres。
@export var items: Array[HotelItemDefinition] = []
