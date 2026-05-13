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

@export var interactions: Array[InteractionData] = []

# Each: { "position": Vector3, "type": "dialogue"/"chest"/..., "dialogue_id": "greeting", "one_shot": true }


# Encounter settings
@export var encounters_enabled: bool = true
@export var encounter_chance: float = 0.05               # probability per check
@export var encounter_step_distance: float = 2.0   



@export var enemy_pool: Array[Array] = [
	["slime"],
	["fox", "slime"],
	["fox"]
]   # each element is a possible formation

# Optional: music track, ambience, etc.
# @export var background_music: AudioStream

@export var music_area: String = ""            # e.g. "town", "forest"
