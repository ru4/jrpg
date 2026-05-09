class_name Routine
extends Node

@export var wander_range: float = 2.0
@export var idle_time: float = 3.0
@export var speed: float = 1.0
@export var face_player_on_interact: bool = true   # the NPC turns to you when you talk

enum State { IDLE, WANDER, PAUSED }

var state: State = State.IDLE
var timer: float = 0.0
var start_position: Vector3
var target_position: Vector3

# Reference to the parent (the Interactable node)
@onready var parent_node: Node3D = get_parent()

func _ready():
	start_position = parent_node.global_position
	timer = randf_range(1.0, idle_time)

	# Listen to dialogue events to pause/resume
	EventBus.dialogue_started.connect(_on_dialogue_started)
	EventBus.dialogue_ended.connect(_on_dialogue_ended)

func _on_dialogue_started():
	# Only pause if *our* NPC is the one being spoken to (optional – we can just pause globally,
	# but it's nicer to only pause the specific NPC).
	# We need to know which ID triggered the dialogue. We'll use a signal arg later, or simply:
	# For now, we can pause every NPC – it's safe and simpler.
	state = State.PAUSED

	# Face the player
	if face_player_on_interact and parent_node.has_method("get_player"):
		var player = parent_node.player
		if player:
			var dir = player.global_position - parent_node.global_position
			dir.y = 0
			if dir.length() > 0.01:
				parent_node.look_at(parent_node.global_position + dir, Vector3.UP)

func _on_dialogue_ended():
	state = State.IDLE
	timer = randf_range(0.5, idle_time)   # small pause before moving again

func _process(delta):
	if state == State.PAUSED:
		return

	match state:
		State.IDLE:
			timer -= delta
			if timer <= 0.0:
				_pick_new_target()
				state = State.WANDER

		State.WANDER:
			var dist = parent_node.global_position.distance_to(target_position)
			if dist < 0.1:
				state = State.IDLE
				timer = randf_range(1.0, idle_time)
			else:
				var dir = (target_position - parent_node.global_position).normalized()
				parent_node.global_position += dir * speed * delta

func _pick_new_target():
	var offset = Vector3(
		randf_range(-wander_range, wander_range),
		0,
		randf_range(-wander_range, wander_range)
	)
	target_position = start_position + offset
