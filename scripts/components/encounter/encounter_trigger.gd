class_name EncounterTrigger
extends Node

var player: CharacterBody3D
var chance: float = 0.0
var step_distance: float = 2.0
var distance_accum: float = 0.0
var last_pos: Vector3 = Vector3.ZERO

# enemy_pool is an array of possible formations (each formation is an array of enemy names)
var enemy_pool: Array[Array] = [["slime"]]

func _ready():
	EventBus.transition_started.connect(_on_transition_started)
	EventBus.transition_ended.connect(_on_transition_ended)

var _encounters_paused: bool = false

func _on_transition_started():
	_encounters_paused = true

func _on_transition_ended():
	_encounters_paused = false


func setup(p: CharacterBody3D, cfg: Dictionary) -> void:
	player = p
	chance = cfg.get("chance", 0.0)
	step_distance = cfg.get("step_distance", 2.0)
	enemy_pool = cfg.get("enemy_pool", [["slime"]])
	last_pos = player.global_transform.origin

func _process(_delta):	
	if not player or chance <= 0.0 or _encounters_paused:
		return
	var pos = player.global_transform.origin
	distance_accum += pos.distance_to(last_pos)
	last_pos = pos
	if distance_accum >= step_distance:
		distance_accum = 0.0
		if randf() < chance:
			
			# Pick one formation from the pool at random
			var formation = enemy_pool[randi() % enemy_pool.size()]
			EventBus.battle_started.emit({ "enemies": formation })
