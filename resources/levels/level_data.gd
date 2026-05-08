class_name LevelData
extends Resource

# The .glb file containing Camera3D, walkable mesh (with collision), and PlayerSpawn marker
@export var level_glb: PackedScene

# The pre-rendered 2D background to display behind the 3D viewport
@export var background: Texture2D

# The pre-rendered 2D foreground to display behind the 3D viewport
@export var foreground_near: Texture2D       # always on top
@export var foreground_far: Texture2D        # sorted by depth


@export var depth_cutoff: float = 5.0        # world Z (or Y) where the far layer switches

# Dialogue triggers placed in the level
@export var dialogue_triggers: Array[Dictionary] = [{ "position": Vector3(2.0, 0.5, 3.0), "size": Vector3(1.5, 1.5, 1.5), "dialogue_id": "greeting" }]   
# Expected format: { "position": Vector3, "size": Vector3, "dialogue_id": "greeting" }

# Encounter settings
@export var encounters_enabled: bool = true
@export var encounter_chance: float = 0.05               # probability per check
@export var encounter_step_distance: float = 2.0   


@export var spawn_point: String = ""          # empty = "PlayerSpawn", otherwise e.g. "PlayerSpawn_LeftDoor"

@export var enemy_pool: Array[Array] = [
	["slime"],
	["fox", "slime"],
	["fox"]
]   # each element is a possible formation

# Optional: music track, ambience, etc.
# @export var background_music: AudioStream
