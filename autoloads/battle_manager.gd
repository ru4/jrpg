# battle_manager.gd (autoload)
extends Node

func _ready():
	EventBus.battle_started.connect(_on_battle_started)
	EventBus.battle_ended.connect(_on_battle_ended)

func _on_battle_started(encounter_data: Dictionary):
	# Tell the director to switch to the battle screen
	SceneDirector.load_battle(encounter_data)

func _on_battle_ended(result: String):
	# Tell the director to go back to exploration
	SceneDirector.return_to_exploration()
