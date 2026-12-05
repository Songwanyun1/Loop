class_name HotelAudioLibrary
extends Resource

@export var cues: Array[HotelAudioCue] = []
@export_range(4, 48) var max_voices: int = 20
## 持续声音也从库中选取，留空即可禁用背景音乐或环境声。
@export var ambience: StringName = &"ambience"
@export var music: StringName = &""

func find(id: StringName) -> HotelAudioCue:
	for cue in cues:
		if cue != null and cue.id == id:
			return cue
	return null
