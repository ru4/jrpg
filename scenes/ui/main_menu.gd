class_name MainMenu
extends Control

@onready var continue_button: Button = $VBoxContainer/ContinueButton

func _ready() -> void:
	# Enable "Continue" only if a save file exists
	continue_button.disabled = not SaveManager.has_save()

	$VBoxContainer/NewGameButton.pressed.connect(_on_new_game)
	continue_button.pressed.connect(_on_continue)
	$VBoxContainer/QuitButton.pressed.connect(_on_quit)

func _on_new_game() -> void:
	SaveManager.delete_save()           # clear old save
	GameState.reset_to_defaults()       # we'll add this helper
	SceneDirector.start_new_game()

func _on_continue() -> void:
	SaveManager.load_game()
	SceneDirector.continue_game()


func _on_quit() -> void:
	get_tree().quit()