class_name SkillData
extends Resource

@export var skill_id: String = ""
@export var skill_name: String = ""
@export_multiline var description: String = ""

@export_enum("damage", "heal", "poison", "buff", "debuff") var effect_type: String = "damage"
@export var effect_value: int = 0

@export_enum("mp", "stamina", "ammo") var resource_type: String = "mp"
@export var resource_cost: int = 0

@export_enum("single_enemy", "all_enemies", "single_ally", "all_allies", "self") var target_type: String = "single_enemy"

@export var required_level: int = 1
@export var icon: Texture2D
