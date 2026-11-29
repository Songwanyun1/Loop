extends Node
## 槽位仅保存物品实例 ID；大件规则和转移操作后续接入。

signal inventory_changed

enum Slot { LEFT_HAND, RIGHT_HAND, POCKET_A, POCKET_B }

var slots: Array[StringName] = [&"", &"", &"", &""]
