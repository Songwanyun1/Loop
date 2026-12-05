class_name HotelRecipeDefinition
extends Resource

@export_group("配方信息")
## 全局唯一且稳定的配方ID，例如 bound_knife。
@export var recipe_id: StringName
@export var enabled: bool = true
@export_group("材料与产物")
## 拖入Data/ItemLibrary.tres中已登记的物品资源；每次生成一件。
@export var product: HotelItemDefinition
## 每一项创建HotelRecipeIngredient，再设置物品与数量。
@export var ingredients: Array[HotelRecipeIngredient] = []
@export_group("材料范围及成品放置")
## 材料统一从两手、口袋与当前房间脚边取用，不检查空手或持握方式。
@export_range(24, 240) var ground_range: float = 120.0
## 成品放脚边，或者验证消耗材料后的背包容量。
@export var output_to_ground: bool = false
