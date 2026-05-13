class_name InteractionSpawner
extends Node

const INTERACTABLE_SCENE = preload("res://scenes/exploration/interactable.tscn")
const ROUTINE_SCRIPT   = preload("res://scripts/components/interaction/routine.gd")

func setup(interactions: Array, parent_viewport: SubViewport) -> void:
	for entry in interactions:
		var data = entry as InteractionData
		var obj = INTERACTABLE_SCENE.instantiate()
		obj.data = data   
		obj.position = data.position                   
		parent_viewport.add_child(obj)

		if data.has_routine:
			var routine_node = Node.new()
			routine_node.name = "Routine"
			routine_node.set_script(ROUTINE_SCRIPT)
			obj.add_child(routine_node)
