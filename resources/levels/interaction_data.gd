class_name InteractionData
extends Resource

@export var position: Vector3 = Vector3.ZERO
@export_enum("dialogue", "chest", "painting", "save_point", "level_exit") var type: String = "dialogue"
@export var id: String = ""                       # unique instance id (e.g. "shopkeeper_1")
@export var dialogue_id: String = ""              # for dialogue & painting & chest etc.
@export var one_shot: bool = true
@export var has_routine: bool = false

@export var interaction_distance: float = 2.0          # ← add this

# Only used when type == "level_exit"
@export_file("*.tres") var target_level_path: String = ""   # file picker for LevelData .tres files
@export var target_spawn_point: String = ""