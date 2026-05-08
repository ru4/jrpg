extends Node

@export var animation_tree: AnimationTree
@export var blend_smooth_weight: float = 8.0
@export var walk_speed: float = 5.0
@export var run_multiplier: float = 1.8

var smoothed_blend: float = 0.0

func _ready():
	if animation_tree:
		animation_tree.active = true

func update(velocity: Vector3) -> void:
	if not animation_tree:
		return

	var horizontal_speed = Vector2(velocity.x, velocity.z).length()
	var max_walk = walk_speed
	var max_run = walk_speed * run_multiplier

	var target_blend: float
	if horizontal_speed <= max_walk:
		target_blend = (horizontal_speed / max_walk) * 0.6
	else:
		target_blend = 0.6 + (horizontal_speed - max_walk) / (max_run - max_walk) * 0.4
	target_blend = clamp(target_blend, 0.0, 1.0)

	smoothed_blend = lerp(smoothed_blend, target_blend, blend_smooth_weight * get_process_delta_time())
	animation_tree.set("parameters/Locomotion/blend_position", smoothed_blend)
