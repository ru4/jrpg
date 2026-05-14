class_name EquipmentData
extends Resource

@export var equipment_id: String = ""          # "iron_sword", "leather_armor"
@export var equipment_name: String = ""
@export_enum("weapon", "armor") var slot: String = "weapon"
@export var attack_bonus: int = 0
@export var defense_bonus: int = 0
@export var speed_bonus: int = 0
@export var magic_attack_bonus: int = 0
@export var magic_defense_bonus: int = 0
@export var icon: Texture2D = null             # optional