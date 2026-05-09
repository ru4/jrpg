class_name CombatantStats
extends Resource

@export var name: String = "Unknown"
@export var level: int = 1
@export var max_hp: int = 100
@export var current_hp: int = max_hp
@export var speed: int = 10
@export var attack: int = 20
@export var defense: int = 10
@export var exp_yield: int = 10      # EXP given when defeated
@export var gold_yield: int = 5       # Gold given when defeated
@export var exp_to_next: int = 50     # EXP needed for next level (heroes only)
@export var model: PackedScene   # the .glb/.tscn for this combatant
