class_name HotelMainlineDefinition
extends Resource

@export_group("照片谜题")
## 从左到右的正确物品顺序；正向为0度。
@export var photo_items: Array[HotelItemDefinition] = []
@export var photo_images: Array[Texture2D] = []
@export_group("主线参数")
@export_range(1, 30) var exit_seconds: float = 10.0
@export var cabinet_item_id: StringName = &"crowbar_staff"
@export var search_labels: PackedStringArray = ["电视柜抽屉", "衣柜内侧", "电视柜抽屉", "衣柜夹层", "旧日历背面", "电视柜抽屉", "衣柜内袋", "写字桌抽屉", "床头留言", "衣柜内侧", "值班桌抽屉", "文件架档案", "清洁用品架", "清洁柜内侧", "低桌菜单夹", "餐桌菜单夹"]
