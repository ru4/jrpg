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

func load_exploration(level_data: LevelData) -> void:
	pending_level_data = level_data
	await TransitionManager.fade_to_black()
	_clear_screen()
	var level = EXPLORATION_SCENE.instantiate()
	level.pending_data = level_data          # your existing pattern
	get_tree().root.add_child(level)
	current_screen = level
	await TransitionManager.fade_clear()

func load_battle(encounter_data: Dictionary) -> void:
	await TransitionManager.fade_to_black()
	_clear_screen()
	var battle = BATTLE_SCENE.instantiate()
	battle.setup(encounter_data)          # ← inject the data
	get_tree().root.add_child(battle)
	current_screen = battle
	await TransitionManager.fade_clear()

func return_to_exploration() -> void:
	if pending_level_data:
		load_exploration(pending_level_data)


# --- Internal ---
func _clear_screen() -> void:
	if current_screen:
		current_screen.queue_free()
		current_screen = null
