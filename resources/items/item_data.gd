class_name ItemData
extends Resource

@export var item_id: String = ""            # "potion", "antidote", etc.
@export var item_name: String = ""
@export var description: String = ""
@export var effects: Array[EffectData] = []   # multiple effects to apply when used
@export_enum("single_enemy", "all_enemies", "single_ally", "all_allies", "self") var target_type: String = "single_ally"

@export var icon: Texture2D                 # optional – for later UI
