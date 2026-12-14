extends AudioStreamPlayer

const MENU_MUSIC := preload("res://assets/audio/music/FarBeyond Studio - Freebies Vol. 1 - 04 - Tiefsee (CC-BY 4.0).wav")
const DUNGEON_MUSIC := preload("res://assets/audio/music/FarBeyond Studio - Freebies Vol. 1 - 07 - Suspense (CC-BY 4.0).wav")


func _ready() -> void:
	bus = &"Music"   # único acréscimo: o slider de Música passa a controlar este player


func play_menu(volume_db_value := -12.0) -> void:
	_play_track(MENU_MUSIC, volume_db_value)


func play_dungeon(volume_db_value := -12.0) -> void:
	_play_track(DUNGEON_MUSIC, volume_db_value)


func _play_track(track: AudioStream, volume_db_value: float) -> void:
	if stream == track and playing:
		volume_db = volume_db_value
		return
	stream = track
	volume_db = volume_db_value
	play()
