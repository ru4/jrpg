class_name DialogueTriggerSpawner
extends Node

## Spawns 3D dialogue triggers inside a given viewport.
## Completely decoupled from LevelBase.

func setup(triggers: Array, parent_viewport: SubViewport) -> void:
	for trig in triggers:
		var pos: Vector3 = trig["position"]
		var size: Vector3 = trig["size"]
		var dialogue_id: String = trig["dialogue_id"]

		var area = Area3D.new()
		area.position = pos

		var shape = CollisionShape3D.new()
		var box = BoxShape3D.new()
		box.extents = size * 0.5
		shape.shape = box
		area.add_child(shape)

		# One‑shot: emit dialogue event on first enter, then disable
		area.body_entered.connect(
		func(body):

			if body.name == "PlayerCharacter":
				area.set_deferred("monitoring", false)   #  deferred
				EventBus.dialogue_triggered.emit(dialogue_id)
	)

		parent_viewport.add_child(area)
