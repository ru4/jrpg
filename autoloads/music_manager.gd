extends Node

@export var library: MusicLibrary = null

var music_player: AudioStreamPlayer = null
var tween: Tween = null
var current_area: String = ""
var is_battle: bool = false

func _ready() -> void:
	if not library:
		library = load("res://resources/audio/default_music.tres") as MusicLibrary

	music_player = AudioStreamPlayer.new()
	music_player.name = "AudioStreamPlayer"
	music_player.bus = "Music"
	add_child(music_player)

# ------------------------------------------------------------
# Public API (same logic as before, just using library)
# ------------------------------------------------------------
func play_area_music(area_name: String, crossfade: bool = true) -> void:
	if is_battle:
		return
	if area_name == current_area and music_player.playing:
		return

	current_area = area_name
	var stream = library.area_tracks.get(area_name, null)
	if stream == null:
		return
	_crossfade_to(stream, crossfade)

func play_battle_music() -> void:
	if library.battle_music == null or is_battle:
		return
	is_battle = true
	_crossfade_to(library.battle_music, true)

func resume_area_music() -> void:
	if not is_battle:
		return
	is_battle = false
	_crossfade_to(library.area_tracks.get(current_area, null), true)

# ------------------------------------------------------------
# Internal
# ------------------------------------------------------------
func _crossfade_to(new_stream: AudioStream, fade: bool = true) -> void:
	if tween and tween.is_valid():
		tween.kill()
	tween = create_tween()

	if fade:
		tween.tween_property(music_player, "volume_db", -60, 0.5)
		tween.tween_callback(func():
			music_player.stream = new_stream
			music_player.play()
		)
		tween.tween_property(music_player, "volume_db", 0, 0.5)
	else:
		music_player.stream = new_stream
		music_player.play()


