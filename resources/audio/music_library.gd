class_name MusicLibrary
extends Resource

## Dictionary of area names to AudioStream (e.g. "town" -> town.ogg)
@export var area_tracks: Dictionary[String, AudioStream] = {}

## Music played during battles
@export var battle_music: AudioStream = null