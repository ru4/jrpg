# encounter_trigger.gd
class_name EncounterTrigger
extends Node

var player: CharacterBody3D
var chance: float = 0.0
var step_distance: float = 2.0
var distance_accum: float = 0.0
var last_pos: Vector3 = Vector3.ZERO

func setup(p: CharacterBody3D, cfg: Dictionary) -> void:
	player = p
	chance = cfg.get("chance", 0.0)
	step_distance = cfg.get("step_distance", 2.0)
	last_pos = player.global_transform.origin

func _process(_delta):
	if not player or chance <= 0.0:
		return
	var pos = player.global_transform.origin
	distance_accum += pos.distance_to(last_pos)
	last_pos = pos
	if distance_accum >= step_distance:
		distance_accum = 0.0
		if randf() < chance:
			EventBus.battle_started.emit({ "enemies": ["slime"] })
