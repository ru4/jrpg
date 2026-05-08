# boot.gd
extends Node2D

func _ready() -> void:
	await get_tree().process_frame
	var first_level = load("res://resources/levels/level_002.tres") as LevelData
	SceneDirector.load_exploration(first_level)
