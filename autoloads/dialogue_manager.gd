extends CanvasLayer

var dialogue_box_scene: PackedScene = preload("res://scenes/ui/dialogue_box.tscn")
var current_box: Node = null

func start_dialogue(dialogue_resource: Resource):
	# Remove previous box if any
	if current_box:
		current_box.queue_free()
	current_box = dialogue_box_scene.instantiate()
	add_child(current_box)
	current_box.start(dialogue_resource)
	EventBus.dialogue_started.emit()
	
func end_dialogue():
	if current_box:
		current_box.queue_free()
		current_box = null
	EventBus.dialogue_ended.emit()
