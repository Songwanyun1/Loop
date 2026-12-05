@tool
class_name HotelRoomCatalog
extends Resource

## 新房间在检查器登记PackedScene，并配置对应的门和出生点。
@export var rooms: Dictionary[StringName, PackedScene] = {}
