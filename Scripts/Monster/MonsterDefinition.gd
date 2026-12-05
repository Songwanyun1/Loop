class_name HotelMonsterDefinition
extends Resource

@export_group("可替换行走动画")
@export var animation_frames: SpriteFrames
@export var artwork_size: Vector2 = Vector2(60, 128)
@export var animation_names: Dictionary[StringName, StringName] = {
	&"patrol": &"walk", &"chase": &"run", &"investigate": &"walk", &"search": &"walk", &"leaving": &"walk", &"emerging": &"walk", &"windup": &"idle", &"grab": &"grab", &"repelled": &"repelled"
}

@export_group("移动与感知")
@export_range(20, 400) var patrol_speed: float = 95.0
@export_range(40, 500) var investigate_speed: float = 165.0
@export_range(40, 600) var chase_speed: float = 240.0
@export_range(40, 1000) var sight_range: float = 330.0
@export_range(40, 1200) var light_notice_range: float = 780.0
@export_range(20, 600) var hearing_per_strength: float = 220.0
@export_range(0, 500) var portal_sound_cost: float = 120.0
@export_group("巡查与出现")
@export_range(1, 30) var room_search_seconds: float = 5.0
@export_range(1, 60) var return_seconds: float = 15.0
@export_range(0, 10) var spawn_grace: float = 3.0
@export_range(0, 4) var portal_seconds: float = 0.6
## 仅从这些房间出门返回走廊；避开玩家当前房间及屏幕可见的出入口。
@export var spawn_rooms: Array[StringName] = [&"room_401", &"room_402", &"room_405", &"room_301", &"staff_room", &"cleaning_room", &"dining_room"]
@export_group("抓取与驱离")
@export_range(15, 150) var grab_distance: float = 40.0
@export_range(0.1, 3) var grab_windup: float = 0.65
@export_range(0.3, 5) var grab_seconds: float = 1.4
@export_range(0.2, 5) var repel_seconds: float = 0.8
@export_range(0.1, 3) var door_safety_seconds: float = 0.8
@export_group("表现素材 可为空")
@export var body_texture: Texture2D
## 可选横向帧序列；留空时播放程序绘制的抓取/挣扎演出。
@export var grab_frames: Array[Texture2D] = []
@export var patrol_color: Color = Color(0.24, 0.27, 0.23)
@export var outline_color: Color = Color(0.72, 0.77, 0.65, 0.85)
