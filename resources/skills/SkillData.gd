class_name SkillData
extends Resource

@export var skill_id: String = ""
@export var skill_name: String = ""
@export var description: String = ""
@export var effect_type: String = ""        # "damage", "heal", "poison", "buff", etc.
@export var effect_value: int = 0
@export var resource_type: String = ""      # "mp", "stamina", "ammo"
@export var resource_cost: int = 0
@export var target_type: String = ""        # "single_enemy", "all_enemies", "single_ally", "self"
@export var required_level: int = 1
@export var icon: Texture2D                 # optional
