class_name InteractionSpawner
extends Node

const INTERACTABLE_SCENE = preload("res://scenes/exploration/interactable.tscn")
const ROUTINE_SCRIPT   = preload("res://scripts/components/interaction/routine.gd")

func setup(interactions: Array, parent_viewport: SubViewport) -> void:
	for entry in interactions:
		# 1. Create the Interactable
		var obj = INTERACTABLE_SCENE.instantiate()
		obj.position          = entry["position"]
		obj.interaction_type  = entry["type"]
		obj.id                = entry.get("id", "")
		obj.dialogue_id       = entry.get("dialogue_id", "")
		obj.one_shot          = entry.get("one_shot", true)
		parent_viewport.add_child(obj)

		# 2. Attach a Routine node if requested
		if entry.get("has_routine", false):
			var routine_node = Node.new()
			routine_node.name = "Routine"
			routine_node.set_script(ROUTINE_SCRIPT)
			obj.add_child(routine_node)
