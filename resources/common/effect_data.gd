class_name EffectData
extends Resource

@export_enum("damage","heal_hp", "heal_mp", "heal_stamina", "heal_ammo", "cure_poison", "revive") var effect_type: String = "heal_hp"
@export var value: int = 0
@export var stat_scale: bool = false   # if true, effect_value is multiplied by user's attack or magic_attack
