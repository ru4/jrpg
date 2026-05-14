extends CharacterBody3D

# --------------------------------------------------
# Movement
# --------------------------------------------------
@export var walk_speed: float = 4.0
@export var run_speed: float = 7.0

# Higher = snappier
@export var acceleration: float = 24.0
@export var deceleration: float = 36.0

# --------------------------------------------------
# Rotation
# --------------------------------------------------
@export var rotation_speed: float = 12.0

# --------------------------------------------------
# Dependencies
# --------------------------------------------------
var constraint_func: Callable = func(pos, _prev): return pos
var animation_controller = null

func setup(config: Dictionary = {}) -> void:

	if config.has("constraint_func"):
		constraint_func = config["constraint_func"]

	if config.has("animation_controller"):
		animation_controller = config["animation_controller"]

func _ready() -> void:
	add_to_group("player")

func _physics_process(delta: float) -> void:

	var previous_position: Vector3 = global_position

	# --------------------------------------------------
	# Input
	# --------------------------------------------------
	var input: Vector2 = Input.get_vector(
		"ui_left",
		"ui_right",
		"ui_up",
		"ui_down"
	)

	# Fixed-camera movement
	# Up = forward on screen
	var move_dir: Vector3 = Vector3(
		input.x,
		0.0,
		input.y
	)

	# Prevent faster diagonal movement
	if move_dir.length() > 1.0:
		move_dir = move_dir.normalized()

	# --------------------------------------------------
	# Speed
	# --------------------------------------------------
	var target_speed: float = walk_speed

	if Input.is_action_pressed("run"):
		target_speed = run_speed

	var target_velocity: Vector3 = move_dir * target_speed

	# --------------------------------------------------
	# Smooth acceleration / deceleration
	# --------------------------------------------------
	var accel: float = (
		acceleration
		if move_dir != Vector3.ZERO
		else deceleration
	)

	velocity.x = move_toward(
		velocity.x,
		target_velocity.x,
		accel * delta
	)

	velocity.z = move_toward(
		velocity.z,
		target_velocity.z,
		accel * delta
	)

	velocity.y = 0.0

	# --------------------------------------------------
	# Rotation
	# --------------------------------------------------
	if move_dir != Vector3.ZERO:

		var target_angle: float = atan2(
			move_dir.x,
			move_dir.z
		)

		rotation.y = lerp_angle(
			rotation.y,
			target_angle,
			rotation_speed * delta
		)

	# --------------------------------------------------
	# Move
	# --------------------------------------------------
	move_and_slide()

	# --------------------------------------------------
	# Walk-area constraint
	# --------------------------------------------------
	global_position = constraint_func.call(
		global_position,
		previous_position
	)

	# Prevent edge jitter
	var actual_move: Vector3 = (
		global_position - previous_position
	)

	if abs(actual_move.x) < 0.001:
		velocity.x = 0.0

	if abs(actual_move.z) < 0.001:
		velocity.z = 0.0

	# --------------------------------------------------
	# Animation
	# --------------------------------------------------
	if animation_controller:

		var horizontal_speed: float = Vector2(
			velocity.x,
			velocity.z
		).length()

		var blend: float = clamp(
			horizontal_speed / run_speed,
			0.0,
			1.0
		)

		animation_controller.update(blend)

	GameState.player_position = global_position
