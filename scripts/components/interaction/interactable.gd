class_name Interactable
extends Node3D

@export var data: InteractionData = null

var player: CharacterBody3D = null
var used: bool = false
var can_interact: bool = true
var dialogue_cooldown: float = 0.0

func _ready():
	if data == null:
		push_error("Interactable missing InteractionData")
		return

	var players = get_tree().get_nodes_in_group("player")
	if players.size() > 0:
		player = players[0] as CharacterBody3D

	if data.one_shot and GameState.is_interaction_used(data.id):
		used = true

	EventBus.dialogue_started.connect(_on_dialogue_started)
	EventBus.dialogue_ended.connect(_on_dialogue_ended)

	EventBus.transition_started.connect(_on_transition_started)
	EventBus.transition_ended.connect(_on_transition_ended)

func _process(delta):
	# Lazy-find player if not found yet
	if not player:
		var players = get_tree().get_nodes_in_group("player")
		if players.size() > 0:
			player = players[0] as CharacterBody3D

	if not player or not can_interact:
		return

	# Count down dialogue cooldown
	if dialogue_cooldown > 0.0:
		dialogue_cooldown -= delta
		return

	if data.one_shot and used:
		return

	if global_position.distance_to(player.global_position) <= data.interaction_distance:
		if Input.is_action_just_pressed("interact"):
			_activate()

func _on_dialogue_started():
	can_interact = false

func _on_dialogue_ended():
	can_interact = true
	dialogue_cooldown = 0.2   # small delay so the same keypress doesn't re‑trigger

func _on_transition_started():
	can_interact = false

func _on_transition_ended():
	can_interact = true
	
func _activate():
	if data.one_shot:
		GameState.set_interaction_used(data.id, true)
		used = true

	match data.type:
		"dialogue", "npc", "painting", "chest":
			EventBus.dialogue_triggered.emit(data.dialogue_id)
		"save_point":
			EventBus.dialogue_triggered.emit(data.dialogue_id)
			EventBus.save_requested.emit()
		"level_exit":
			_use_level_exit()

func _use_level_exit():
	if data.target_level_path == "":
		return
	SceneDirector.load_level_from_path(data.target_level_path, data.target_spawn_point)

