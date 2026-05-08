# boot.gd
extends Node2D

func _ready() -> void:
	await get_tree().process_frame
	var first_level = load("res://resources/levels/level_002.tres") as LevelData
	SceneDirector.load_exploration(first_level)
	
	# Force battle after 2 seconds (for testing)
	await get_tree().create_timer(2.0).timeout
