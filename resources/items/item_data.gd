class_name ItemData
extends Resource

@export var item_id: String = ""            # "potion", "antidote", etc.
@export var item_name: String = ""
@export var description: String = ""
@export var effect_type: String = ""        # "heal_hp", "heal_mp", "cure_poison", etc.
@export var effect_value: int = 0           # e.g., 50 for a potion
@export var icon: Texture2D                 # optional – for later UI
