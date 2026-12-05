class_name HotelItemDefinition
extends Resource

## 系统 4：静态类型配置；实例状态不回写资源。
@export_group("基础信息")
@export var type_id: StringName
@export var display_name: String
@export_multiline var description: String
@export_group("携带与保护")
@export var two_handed: bool = false
@export var record_only: bool = false
@export var flashlight: bool = false
@export var return_to_403: bool = false
@export var critical: bool = false
@export var tint: Color = Color(0.45, 0.8, 0.75)

## UI 大图预留，未配置时保留空白展示区域。
@export_group("物品图片")
@export var preview_texture: Texture2D
@export var world_texture: Texture2D
@export var hand_texture: Texture2D
## 合成列表、材料卡和底栏共用；未填时合成使用通用物品图。
@export var icon_texture: Texture2D

## 使用契约：空kind表示材料；外部系统未接入时不得消耗物品。
@export_group("使用与治疗")
@export var use_kind: StringName
@export var use_seconds: float = 0.0
@export var max_uses: int = -1
@export var working_hands: int = 1
@export_range(1, 2) var heal_levels: int = 1
@export_group("场景与记录")
@export var portable: bool = true
@export var evidence: bool = false
@export var evidence_body: String
@export var pending_system: String
