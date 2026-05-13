extends Node

# Screen factories
const EXPLORATION_SCENE = preload("res://scenes/exploration/level_base.tscn")
const BATTLE_SCENE = preload("res://scenes/battle/battle_scene.tscn")

var current_screen: Node = null
var pending_level_data: LevelData = null   # remember what level to reload after battle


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
	var first_level = load("res://resources/levels/level_002.tres") as LevelData
	load_exploration(first_level)

func continue_game() -> void:
	if GameState.current_level_path == "":
		start_new_game()
		return
	var level_data = load(GameState.current_level_path) as LevelData
	level_data.spawn_point = GameState.spawn_point
	load_exploration(level_data)


func load_exploration(level_data: LevelData) -> void:
	pending_level_data = level_data

	# Store current level info in GameState for saving
	if level_data:
		GameState.current_level_path = level_data.resource_path
		GameState.spawn_point = level_data.spawn_point if level_data.spawn_point != "" else "PlayerSpawn"
	else:
		push_error("SceneDirector.load_exploration called with null LevelData")
		return

	# --- Music ---
	if level_data.music_area != "":
		MusicManager.play_area_music(level_data.music_area)


	await TransitionManager.fade_to_black()
	_clear_screen()
	var level = EXPLORATION_SCENE.instantiate()
	level.pending_data = level_data          # your existing pattern
	get_tree().root.add_child(level)
	current_screen = level
	await TransitionManager.fade_clear()

func load_battle(encounter_data: Dictionary) -> void:
	MusicManager.play_battle_music()
	await TransitionManager.fade_to_black()
	_clear_screen()
	var battle = BATTLE_SCENE.instantiate()
	get_tree().root.add_child(battle)
	current_screen = battle
	await TransitionManager.fade_clear()

func return_to_exploration() -> void:
	MusicManager.resume_area_music()
	
	if pending_level_data:
		load_exploration(pending_level_data)


# --- Internal ---
func _clear_screen() -> void:
	if current_screen:
		current_screen.queue_free()
		current_screen = null
