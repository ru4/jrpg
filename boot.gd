# boot.gd
extends Node2D

func _ready() -> void:
    await get_tree().process_frame
    SceneDirector.load_main_menu()