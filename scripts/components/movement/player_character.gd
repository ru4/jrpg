extends CharacterBody3D

# ---------- Movement ----------
@export var speed: float = 5.0
@export var run_multiplier: float = 1.8
@export var acceleration: float = 15.0
@export var deceleration: float = 10.0

# ---------- Input smoothing ----------
@export var input_smooth_weight: float = 7.0      # direction lerp strength (higher = snappier)

# ---------- Rotation ----------
@export var rotation_speed: float = 8.0           # radians per second
@export var rotation_dead_zone: float = 0.8       # radians (~45°) – full speed inside this
@export var rotation_slowdown_range: float = 1.2  # radians – speed reaches 0 at dead_zone + range

# ---------- Internal state ----------
var current_speed: float = 0.0
var last_move_dir: Vector3 = Vector3.FORWARD
var input_dir: Vector2 = Vector2.ZERO

# ---------- Injected dependencies ----------
var constraint_func: Callable = func(pos, _prev): return pos
var animation_controller = null
var gravity: float = 0.0
var use_floor_snap: bool = false

func setup(config: Dictionary = {}) -> void:
	if config.has("constraint_func"):   constraint_func = config["constraint_func"]
	if config.has("animation_controller"): animation_controller = config["animation_controller"]
	if config.has("gravity"):           gravity = config["gravity"]
	if config.has("use_floor_snap"):    use_floor_snap = config["use_floor_snap"]

func _ready() -> void:
	add_to_group("player")

func _physics_process(delta: float) -> void:
	var previous_position = global_transform.origin

	# --- Read and smooth input direction ---
	var raw_input = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if raw_input.length() < 0.1:
		input_dir = Vector2.ZERO
	else:
		input_dir = input_dir.lerp(raw_input, input_smooth_weight * delta)
		if input_dir.length() > 0.1:
			input_dir = input_dir.normalized()

	var is_running = Input.is_action_pressed("run")
	var target_speed = speed * (run_multiplier if is_running else 1.0)

	# --- Movement & rotation ---
	if input_dir.length() > 0.1:
		var move_dir = Vector3(input_dir.x, 0, input_dir.y)

		# Rotation – turn gradually toward desired direction
		var target_transform = global_transform.looking_at(global_position + move_dir, Vector3.UP, true)
		var raw_target_y = target_transform.basis.get_euler().y
		var shortest_delta = angle_difference(rotation.y, raw_target_y)
		rotation.y = move_toward(rotation.y, rotation.y + shortest_delta, rotation_speed * delta)

		# Reduce speed when turning sharply (no 360° spins while sprinting)
		var angle_diff = abs(shortest_delta)
		var alignment_factor = 1.0
		if angle_diff > rotation_dead_zone:
			alignment_factor = clamp(1.0 - (angle_diff - rotation_dead_zone) / rotation_slowdown_range, 0.0, 1.0)

		# Smooth acceleration
		current_speed = move_toward(current_speed, target_speed, acceleration * delta)
		velocity = move_dir * (current_speed * alignment_factor)
		last_move_dir = move_dir
	else:
		# Smooth deceleration – continue sliding in last direction
		current_speed = move_toward(current_speed, 0.0, deceleration * delta)
		if current_speed < 0.01:
			current_speed = 0.0
			velocity = Vector3.ZERO
		else:
			velocity = last_move_dir * current_speed

	move_and_slide()

	# --- Apply walk‑area constraint (injected) ---
	var constrained = constraint_func.call(global_transform.origin, previous_position)
	global_transform.origin = constrained

	# Freeze velocity on blocked axes (prevents edge jitter)
	var actual_move = constrained - previous_position
	if abs(actual_move.x) < 0.001:   velocity.x = 0
	if abs(actual_move.z) < 0.001:   velocity.z = 0
	velocity.y = 0

	# --- Delegate animation (injected) ---
	if animation_controller:
		animation_controller.update(velocity)

	GameState.player_position = global_transform.origin
