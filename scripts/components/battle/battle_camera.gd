class_name BattleCamera
extends Camera3D

# --------------------------------------------------
# Camera rigs
# --------------------------------------------------
@export var party_camera_rig: Marker3D
@export var enemy_camera_rig: Marker3D
@export var center_camera_rig: Marker3D
@export var victory_camera_rig: Marker3D
@export var enable_enemy_camera: bool = false
# --------------------------------------------------
# Focus
# --------------------------------------------------
@export var look_offset: Vector3 = Vector3(
	0.0,
	1.5,
	0.0
)

# --------------------------------------------------
# Movement
# --------------------------------------------------
@export var camera_move_duration: float = 0.45

# --------------------------------------------------
# Effects
# --------------------------------------------------
@export var idle_sway_amount: float = 0.2

@export var shake_intensity: float = 0.3
@export var shake_decay: float = 5.0

# --------------------------------------------------
# Victory
# --------------------------------------------------
@export var victory_rotation_speed: float = 0.5
@export var victory_radius: float = 7.5

# --------------------------------------------------
# Internal state
# --------------------------------------------------
var targets: Dictionary[String, Node3D] = {}

var current_focus_target: Vector3 = Vector3.ZERO

var shake_amount: float = 0.0
var idle_time: float = 0.0

var is_action_animating: bool = false
var pending_victory: bool = false

var victory_mode: bool = false
var victory_center: Vector3 = Vector3.ZERO
var victory_angle: float = 0.0

var current_camera_rig: Marker3D

var camera_tween: Tween

# --------------------------------------------------
# Ready
# --------------------------------------------------
func _ready() -> void:

	current_camera_rig = center_camera_rig

	if center_camera_rig:

		global_position = center_camera_rig.global_position
		global_rotation = center_camera_rig.global_rotation

		current_focus_target = (
			center_camera_rig.global_position +
			(-center_camera_rig.global_basis.z * 10.0)
		)

	EventBus.battle_event.connect(_on_battle_event)
	EventBus.action_sequence_complete.connect(_on_action_sequence_complete)
	EventBus.battle_victory.connect(_on_battle_victory)
	EventBus.battle_defeat.connect(_on_battle_defeat)
	EventBus.battle_initialized.connect(_on_battle_initialized)
	EventBus.attack_hit.connect(_on_attack_hit_camera)


# --------------------------------------------------
# Process
# --------------------------------------------------
func _process(delta: float) -> void:

	idle_time += delta

	_update_victory_camera(delta)

	# --------------------------------------------------
	# Idle sway
	# --------------------------------------------------
	var sway: Vector3 = Vector3(
		sin(idle_time * 0.7) * idle_sway_amount,
		cos(idle_time * 0.5) * idle_sway_amount * 0.5,
		cos(idle_time * 0.6) * idle_sway_amount
	)

	# --------------------------------------------------
	# Shake
	# --------------------------------------------------
	var shake_offset: Vector3 = Vector3.ZERO

	if shake_amount > 0.01:

		shake_offset = Vector3(
			randf_range(-shake_amount, shake_amount),
			randf_range(-shake_amount, shake_amount),
			randf_range(-shake_amount, shake_amount)
		)

		shake_amount = lerp(
			shake_amount,
			0.0,
			shake_decay * delta
		)

	# --------------------------------------------------
	# Final look target
	# --------------------------------------------------
	var final_target: Vector3 = (
		current_focus_target +
		sway
	)

	look_at(
		final_target + shake_offset,
		Vector3.UP
	)

# --------------------------------------------------
# Register target
# --------------------------------------------------
func register_target(
	id: String,
	node: Node3D
) -> void:

	targets[id] = node

# --------------------------------------------------
# Shake
# --------------------------------------------------
func shake(amount: float) -> void:

	shake_amount = max(
		shake_amount,
		amount
	)

# --------------------------------------------------
# Camera move helper
# --------------------------------------------------
func move_camera(
	position: Vector3,
	target: Vector3,
	duration: float,
	cut: bool
) -> void:

	current_focus_target = target

	# --------------------------------------------------
	# HARD CUT
	# --------------------------------------------------
	if cut:

		if camera_tween:
			camera_tween.kill()

		global_position = position

		look_at(
			current_focus_target,
			Vector3.UP
		)

		return

	# --------------------------------------------------
	# SMOOTH MOVE
	# --------------------------------------------------
	if camera_tween:
		camera_tween.kill()

	camera_tween = create_tween()

	camera_tween.set_trans(Tween.TRANS_CUBIC)
	camera_tween.set_ease(Tween.EASE_OUT)

	camera_tween.tween_property(
		self,
		"global_position",
		position,
		duration
	)

# --------------------------------------------------
# Battle init
# --------------------------------------------------
func _on_battle_initialized(
	_party: Dictionary,
	_enemies: Dictionary
) -> void:

	victory_mode = false
	shake_amount = 0.0
	is_action_animating = false
	pending_victory = false

	if center_camera_rig:

		move_camera(
			center_camera_rig.global_position,
			center_camera_rig.global_position +
			(-center_camera_rig.global_basis.z * 10.0),
			0.0,
			true
		)

# --------------------------------------------------
# Action camera
# --------------------------------------------------
func _on_battle_event(meta: Dictionary) -> void:

	if meta.get("type") != "action":
		return

	victory_mode = false
	is_action_animating = true

	var attacker_id: String = meta["attacker_id"]
	var target_ids: Array = meta.get("target_ids", [])

	if not targets.has(attacker_id):
		return

	var attacker: Node3D = targets[attacker_id]

	# --------------------------------------------------
	# Select rig
	# --------------------------------------------------
	var selected_rig: Marker3D

	if attacker_id in GameState.party_members:
		selected_rig = party_camera_rig
	else:
		# Optional enemy-side camera
		if enable_enemy_camera:
			selected_rig = enemy_camera_rig
		else:
			selected_rig = center_camera_rig

	# --------------------------------------------------
	# Detect side switch
	# --------------------------------------------------
	var changing_sides: bool = (
		# (current_camera_rig == party_camera_rig and selected_rig == enemy_camera_rig)
		# or
		# (current_camera_rig == enemy_camera_rig and selected_rig == party_camera_rig)
		false
	)

	current_camera_rig = selected_rig

	# --------------------------------------------------
	# Rig offset
	# --------------------------------------------------
	var rig_offset: Vector3 = (
		selected_rig.global_position -
		selected_rig.get_parent_node_3d().global_position
	)

	# --------------------------------------------------
	# Default framing
	# --------------------------------------------------
	var focus_target: Vector3 = (
		attacker.global_position +
		look_offset
	)

	var camera_position: Vector3 = (
		attacker.global_position +
		rig_offset
	)

	# --------------------------------------------------
	# Midpoint framing
	# --------------------------------------------------
	if target_ids.size() > 0:

		var first_target: String = target_ids[0]

		if targets.has(first_target):

			var target: Node3D = targets[first_target]

			var midpoint: Vector3 = (
				attacker.global_position +
				target.global_position
			) * 0.5

			focus_target = (
				midpoint +
				look_offset
			)

			camera_position = (
				midpoint +
				rig_offset
			)

	# --------------------------------------------------
	# Move camera
	# --------------------------------------------------
	if attacker_id in GameState.party_members:
		move_camera(
			camera_position,
			focus_target,
			camera_move_duration,
			changing_sides
		)

# --------------------------------------------------
# Action complete
# --------------------------------------------------
func _on_action_sequence_complete() -> void:

	is_action_animating = false

	if center_camera_rig:

		move_camera(
			center_camera_rig.global_position,
			center_camera_rig.global_position +
			(-center_camera_rig.global_basis.z * 10.0),
			0.2,
			true
		)

	if pending_victory:

		_play_victory_camera()
		pending_victory = false

# --------------------------------------------------
# Damage
# --------------------------------------------------
func _on_attack_hit_camera() -> void:
	shake(shake_intensity)

# --------------------------------------------------
# Victory
# --------------------------------------------------
func _on_battle_victory(
	_exp: Dictionary,
	_gold: int
) -> void:

	if is_action_animating:

		pending_victory = true
		return

	_play_victory_camera()

func _play_victory_camera() -> void:

	var center: Vector3 = Vector3.ZERO
	var count: int = 0

	for id: String in targets.keys():

		var node: Node3D = targets[id]

		center += node.global_position
		count += 1

	if count == 0:
		return

	center /= float(count)

	victory_center = center
	victory_mode = true

	if victory_camera_rig:

		var offset: Vector3 = (
			victory_camera_rig.global_position -
			victory_camera_rig.get_parent_node_3d().global_position
		)

		victory_radius = Vector2(
			offset.x,
			offset.z
		).length()

		victory_angle = atan2(
			offset.z,
			offset.x
		)

# --------------------------------------------------
# Victory orbit
# --------------------------------------------------
func _update_victory_camera(delta: float) -> void:

	if not victory_mode:
		return

	victory_angle += (
		victory_rotation_speed * delta
	)

	var orbit_position: Vector3 = Vector3(
		cos(victory_angle) * victory_radius,
		victory_camera_rig.position.y,
		sin(victory_angle) * victory_radius
	)

	global_position = (
		victory_center +
		orbit_position
	)

	current_focus_target = (
		victory_center +
		look_offset
	)

# --------------------------------------------------
# Defeat
# --------------------------------------------------
func _on_battle_defeat() -> void:

	victory_mode = false

	if center_camera_rig:

		move_camera(
			center_camera_rig.global_position,
			center_camera_rig.global_position +
			(-center_camera_rig.global_basis.z * 10.0),
			0.2,
			true
		)
