class_name Interactable
extends Node3D

@export var id: String = ""                # unique per instance, e.g. "shopkeeper_1"

@export var interaction_type: String = "npc"   # "npc", "chest", "painting", "save_point"
@export var dialogue_id: String = ""               # used when type == "dialogue"
@export var interaction_distance: float = 2.0
@export var one_shot: bool = true                  # deactivate after first use

var can_interact: bool = true       

var _cooldown_timer: float = 0.0

var player: CharacterBody3D = null
var used: bool = false

func _ready():
	var players = get_tree().get_nodes_in_group("player")
	if players.size() > 0:
		player = players[0]
	
	if one_shot and GameState.interactions_used.get(id, false):
		used = true

	EventBus.dialogue_started.connect(_on_dialogue_started)
	EventBus.dialogue_ended.connect(_on_dialogue_ended)

func _on_dialogue_started():
	can_interact = false

func _on_dialogue_ended():
	_cooldown_timer = 0.1
	can_interact = false
	
	
func _process(delta):
	if not player:
		return

	# If we're in cooldown, wait
	if not can_interact and _cooldown_timer > 0.0:
		_cooldown_timer -= delta
		if _cooldown_timer <= 0.0:
			can_interact = true   # re‑enable after the delay
			_cooldown_timer = 0.0

	if not can_interact:
		return

	if one_shot and used:
		return

	if global_position.distance_to(player.global_position) <= interaction_distance:
		if Input.is_action_just_pressed("interact"):
			_activate()

func _activate():
	if one_shot:
		used = true
		GameState.interactions_used[id] = true  

	match interaction_type:
		"npc":
			EventBus.dialogue_triggered.emit(dialogue_id)
		"chest":
			_open_chest()
		"painting":
			_examine_painting()
		"save_point":
			_use_save_point()
		_:
			EventBus.dialogue_triggered.emit(dialogue_id)   # fallback

func _open_chest():
	# Emit a specific signal, or just use dialogue for now
	EventBus.dialogue_triggered.emit(dialogue_id)   # you can make a custom dialogue
	# Later: emit EventBus.chest_opened.emit(...)

func _examine_painting():
	EventBus.dialogue_triggered.emit(dialogue_id)

func _use_save_point():
	EventBus.dialogue_triggered.emit(dialogue_id)
	EventBus.save_requested.emit()

	# Later: emit EventBus.save_requested.emit()
