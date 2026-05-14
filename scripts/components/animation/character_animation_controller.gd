extends Node

@export var animation_tree: AnimationTree
@export var blend_smooth_weight: float = 8.0

var smoothed_blend: float = 0.0

func _ready() -> void:

	if animation_tree:
		animation_tree.active = true

func update(target_blend: float) -> void:

	if not animation_tree:
		return

	# Smooth animation transitions
	smoothed_blend = lerp(
		smoothed_blend,
		target_blend,
		blend_smooth_weight * get_process_delta_time()
	)

	# Clamp for safety
	smoothed_blend = clamp(
		smoothed_blend,
		0.0,
		1.0
	)

	animation_tree.set(
		"parameters/Locomotion/blend_position",
		smoothed_blend
	)