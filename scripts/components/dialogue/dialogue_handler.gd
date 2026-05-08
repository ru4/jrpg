class_name DialogueHandler
extends Node

func _ready():
	# Listen globally for dialogue triggers
	EventBus.dialogue_triggered.connect(_on_dialogue_triggered)

func _on_dialogue_triggered(dialogue_id: String):
	var res = load("res://resources/dialogue/" + dialogue_id + ".tres")
	if res:
		DialogueManager.start_dialogue(res)
	else:
		push_error("DialogueHandler: resource not found for ", dialogue_id)
