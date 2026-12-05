class_name HotelAudioCue
extends Resource

## 每个声音都是可独立替换的Resource。音量只影响播放，不改变怪物听觉。
@export var id: StringName
@export var stream: AudioStream
@export_enum("SFX", "UI", "Ambience", "Music") var bus: String = "SFX"
@export_range(-60, 6, 0.5) var volume_db: float = -12
@export_range(0.5, 2, 0.01) var pitch: float = 1
@export_range(0, 2, 0.01) var cooldown: float = 0.05
