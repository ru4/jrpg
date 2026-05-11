class_name SaveData
extends Resource

@export var party_members: Array[String] = []
@export var hero_levels: Dictionary = {}        # id -> int
@export var hero_exp: Dictionary = {}            # id -> int
@export var hero_next_level: Dictionary = {}     # id -> int
@export var hero_stats: Dictionary = {}          # id -> CombatantStats (duplicated)
@export var inventory: Dictionary = {}           # item_id -> count

@export var current_level_path: String = ""      # e.g. "res://resources/levels/level_01.tres"
@export var player_position: Vector3 = Vector3.ZERO
@export var spawn_point: String = ""             # e.g. "PlayerSpawn_LeftDoor"

@export var interactions_used: Dictionary = {}   # id -> bool
@export var quest_flags: Dictionary = {}          # flag_name -> value