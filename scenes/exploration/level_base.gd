class_name LevelBase
extends Node2D

@onready var background: TextureRect = $Background
@onready var fg_near: TextureRect = $ForegroundNear
@onready var fg_far: TextureRect = $ForegroundFar
@onready var encounter_trigger: Node = $EncounterTrigger 
@onready var dialogue_trigger_spawner: DialogueTriggerSpawner = $DialogueTriggerSpawner

var depth_cutoff: float

@onready var viewport: SubViewport = $ViewportContainer/Viewport3D

var pending_data: LevelData = null

# Runtime objects
var player: CharacterBody3D
var walk_mesh_body: StaticBody3D
var camera_3d: Camera3D


func _ready() -> void:
	# Now @onready references are valid
	if pending_data:
		setup(pending_data)
		pending_data = null


func setup(data: LevelData) -> void:
	# 1. Apply background
	background.texture = data.background
	
	#forground
	if data.foreground_near:
		fg_near.texture = data.foreground_near
		fg_near.visible = true
	else:
		fg_near.visible = false
	if data.foreground_far:
		fg_far.texture = data.foreground_far
		fg_far.visible = true
		depth_cutoff = data.depth_cutoff
	else:
		fg_far.visible = false
		
	
	# 2. Load the .glb into the viewport
	var level_instance = data.level_glb.instantiate()
	
	viewport.add_child(level_instance)

	# 3. Find and assign the camera
	camera_3d = level_instance.get_node_or_null("Camera3D")
	if not camera_3d:
		# fallback: find any Camera3D recursively
		var cameras = level_instance.find_children("*", "Camera3D")
		if cameras.size() > 0:
			camera_3d = cameras[0]
	if camera_3d:
		camera_3d.current = true
	else:
		push_error("No Camera3D found in level .glb")

	# 4. Find the walk‑mesh collision (auto‑generated StaticBody3D)
	walk_mesh_body = _find_walkable_body(level_instance)

	if not walk_mesh_body:
		push_error("No walkable StaticBody3D found in level .glb")

	# 5. Player spawn point (optional marker inside .glb)
	# --- Player spawn point (from LevelData, falls back to "PlayerSpawn") ---
	var spawn_name = data.spawn_point if data.spawn_point != "" else "PlayerSpawn"
	var spawn_node = level_instance.get_node_or_null(spawn_name) as Node3D

	# If the specified spawn doesn't exist, try the default "PlayerSpawn"
	if not spawn_node and spawn_name != "PlayerSpawn":
		spawn_node = level_instance.get_node_or_null("PlayerSpawn") as Node3D

	# Last resort: pick any node whose name starts with "PlayerSpawn"
	if not spawn_node:
		for child in level_instance.get_children():
			if child.name.begins_with("PlayerSpawn"):
				spawn_node = child as Node3D
				break

	var spawn_transform = spawn_node.global_transform if spawn_node else Transform3D.IDENTITY

	# 6. Instantiate the player character
	player = preload("res://scenes/exploration/player_character.tscn").instantiate()
	viewport.add_child(player)
	player.global_transform = spawn_transform

	# 7. Build constraint (raycast against the walk mesh)
	var constraint = func(pos: Vector3, prev: Vector3) -> Vector3:
		return keep_on_mesh(pos, prev)

	# 8. Inject dependencies into the player
	var anim_ctrl = player.get_node_or_null("AnimationController")
	player.setup({
		"constraint_func": constraint,
		"animation_controller": anim_ctrl,
		"gravity": 0.0,
		"use_floor_snap": false,
	})

	# 9. Setup encounter trigger (if enabled)
	if encounter_trigger and data.encounters_enabled:
		encounter_trigger.setup(player, {
			"chance": data.encounter_chance,
			"step_distance": data.encounter_step_distance,
			"enemy_pool": data.enemy_pool          # ← inject the pool
		})
	# (Note: your comment numbering may shift; adjust as needed)

	# 10. Listen to global dialogue events
	if dialogue_trigger_spawner and data.dialogue_triggers.size() > 0:
		dialogue_trigger_spawner.setup(data.dialogue_triggers, viewport)
		
	
	# 11. Restore player position (e.g., after battle)
	if GameState.player_position != Vector3.ZERO:
		player.global_transform.origin = GameState.player_position
		
	
func _process(_delta):
	#if player:
		#var pz = player.global_transform.origin.z
		#print("Z: %.2f" % pz)
	if not player or not fg_far.visible:
		return
	var player_depth = player.global_transform.origin.z   # or whichever axis represents depth
	# Assume viewport z_index is 1, near foreground is 2 or higher
	if player_depth > depth_cutoff:
		# Player is far → far foreground should be behind the character
		fg_far.z_index = 0          # behind viewport (which is at 1)
	else:
		# Player is near → far foreground should be in front
		fg_far.z_index = 2          # in front of viewport, but behind near foreground



# ---- Walkable mesh constraint (same as before) ----
func keep_on_mesh(current: Vector3, previous: Vector3) -> Vector3:
	if not walk_mesh_body:
		return previous

	var world_3d = player.get_world_3d()
	if not world_3d:
		return previous

	var space_state = world_3d.direct_space_state
	var query = PhysicsRayQueryParameters3D.create(
		current + Vector3.UP * 1.0,
		current + Vector3.DOWN * 5.0
	)
	query.collision_mask = walk_mesh_body.collision_layer
	query.exclude = [player.get_rid()]
	var result = space_state.intersect_ray(query)

	if not result.is_empty():
		return Vector3(current.x, result.position.y, current.z)
	else:
		return previous
		
# ---- Helpers to find the walkable body ----
func _find_walkable_body(root: Node) -> StaticBody3D:
	# Directly get the static body from the known path
	var walk_body = root.get_node_or_null("Plane/StaticBody3D") as StaticBody3D
	if not walk_body:
		return null

	# Hide the visual plane so only the background is seen
	var plane_mesh = root.get_node_or_null("Plane") as MeshInstance3D
	if plane_mesh:
		plane_mesh.visible = false

	return walk_body
