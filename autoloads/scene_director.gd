extends Node

# Screen factories
const EXPLORATION_SCENE = preload("res://scenes/exploration/level_base.tscn")
const BATTLE_SCENE = preload("res://scenes/battle/battle_scene.tscn")

var current_screen: Node = null
var pending_level_data: LevelData = null   # remember what level to reload after battle

var pending_spawn_name: String = "PlayerSpawn"
var restore_player_position: bool = false
var is_transitioning: bool = false



func _ready():
	EventBus.battle_ended.connect(_on_battle_ended)

func _on_battle_ended(result: String):
	return_to_exploration()
	
# --- Public API ---

func load_main_menu() -> void:
	_clear_screen()
	var menu = preload("res://scenes/ui/main_menu.tscn").instantiate()
	get_tree().root.add_child(menu)
	current_screen = menu

func start_new_game() -> void:
	restore_player_position = false
	var first_level = load("res://resources/levels/level_003.tres") as LevelData
	load_exploration(first_level, "Marker_PlayerSpawn")

func continue_game() -> void:
	if GameState.current_level_path == "":
		start_new_game()
		return
	var level_data = load(GameState.current_level_path) as LevelData
	restore_player_position = true 
	load_exploration(level_data, GameState.last_spawn_name)



func load_exploration(level_data: LevelData, spawn_name: String = "PlayerSpawn") -> void:
	if is_transitioning: return
	is_transitioning = true
	EventBus.transition_started.emit()

	pending_level_data = level_data
	pending_spawn_name = spawn_name #remember spawn for after battle
	GameState.current_level_path = level_data.resource_path

	if level_data.music_area != "":
		MusicManager.play_area_music(level_data.music_area)

	await TransitionManager.fade_to_black()
	_clear_screen()
	var level = EXPLORATION_SCENE.instantiate()
	level.pending_data = level_data
	level.restore_player_position = restore_player_position
	level.pending_spawn_name = spawn_name   # ← pass spawn to level
	get_tree().root.add_child(level)
	current_screen = level
	await TransitionManager.fade_clear()
	
	is_transitioning = false
	EventBus.transition_ended.emit()
		
func load_battle() -> void:
	if is_transitioning: return
	is_transitioning = true
	EventBus.transition_started.emit()

	MusicManager.play_battle_music()
	await TransitionManager.fade_to_black()
	_clear_screen()
	var battle = BATTLE_SCENE.instantiate()
	get_tree().root.add_child(battle)
	current_screen = battle
	await TransitionManager.fade_clear()
	
	is_transitioning = false
	EventBus.transition_ended.emit()

func return_to_exploration() -> void:
	
	MusicManager.resume_area_music()
	
	if pending_level_data:
		restore_player_position = true   
		load_exploration(pending_level_data, pending_spawn_name)   # ← use remembered spawn
	

func load_level_from_path(level_path: String, spawn_name: String = "PlayerSpawn") -> void:
	restore_player_position = false
	var level_data = load(level_path) as LevelData
	if level_data:
		load_exploration(level_data, spawn_name)   # already sets pending_spawn_name


		
# --- Internal ---
func _clear_screen() -> void:
	if current_screen:
		current_screen.queue_free()
		current_screen = null
