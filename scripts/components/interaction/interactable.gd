class_name Interactable
extends Node3D

@export var data: InteractionData = null   # ← single source of truth

var player: CharacterBody3D = null
var used: bool = false
var can_interact: bool = true
var _cooldown_timer: float = 0.0


func _ready():
	# DO NOT fetch the player here anymore
	if data == null:
		push_error("Interactable missing InteractionData")
		return
	if data.one_shot and GameState.is_interaction_used(data.id):
		used = true

	EventBus.dialogue_started.connect(_on_dialogue_started)
	EventBus.dialogue_ended.connect(_on_dialogue_ended)

func _on_dialogue_started():
	can_interact = false

func _on_dialogue_ended():
	_cooldown_timer = 0.1
	can_interact = false
	
	
func _process(delta):
	# Lazy‑find the player every frame if we don't have one
	if player == null:
		var players = get_tree().get_nodes_in_group("player")
		if players.size() > 0:
			player = players[0] as CharacterBody3D

	if not player or not can_interact:
		return

	# If we're in cooldown, wait
	if not can_interact and _cooldown_timer > 0.0:
		_cooldown_timer -= delta
		if _cooldown_timer <= 0.0:
			can_interact = true   # re‑enable after the delay
			_cooldown_timer = 0.0

	if not can_interact:
		return

	if data.one_shot and GameState.is_interaction_used(data.id):
		return

	if global_position.distance_to(player.global_position) <= data.interaction_distance:
		if Input.is_action_just_pressed("interact"):
			_activate()

func _activate():
	if data.one_shot:
		used = true
		GameState.interactions_used[data.id] = true  

	match data.type:
		"npc":
			EventBus.dialogue_triggered.emit(data.dialogue_id)
		"chest":
			_open_chest()
		"painting":
			_examine_painting()
		"save_point":
			_use_save_point()
		"level_exit":                           # ← new
			_use_level_exit()
		_:
			EventBus.dialogue_triggered.emit(data.dialogue_id)   # fallback

func _open_chest():
	# Emit a specific signal, or just use dialogue for now
	EventBus.dialogue_triggered.emit(data.dialogue_id)   # you can make a custom dialogue
	# Later: emit EventBus.chest_opened.emit(...)

func _examine_painting():
	EventBus.dialogue_triggered.emit(data.dialogue_id)

func _use_save_point():
	EventBus.dialogue_triggered.emit(data.dialogue_id)
	EventBus.save_requested.emit()


func _use_level_exit():
	if data.target_level_path == "":
		return
	SceneDirector.load_level_from_path(data.target_level_path, data.target_spawn_point)
