# battle_scene.gd
class_name BattleScene
extends Node3D


# Injected when the battle starts
var encounter_data: Dictionary = {}
var pending_data: Dictionary = {}

# UI elements (assign in the scene)
@onready var end_battle_button: Button = $UI/EndBattleButton  # keep for testing
@onready var message_label: Label = $UI/MessageLabel

# Spawn
@onready var player_spawn: Marker3D = $BattleField/PlayerSpawnPoints/PlayerMarker
@onready var enemy_spawn: Marker3D = $BattleField/EnemySpawnPoints/EnemyMarker


func setup(data: Dictionary) -> void:
	pending_data = data                   

func _ready():
	# Now @onready variables are safe
	encounter_data = pending_data
	pending_data = {}
	
	if message_label:
		var enemy_name = encounter_data.get("enemies", ["???"])[0]
		message_label.text = "A wild " + enemy_name + " appears!"
	
	if end_battle_button:
		end_battle_button.pressed.connect(_on_end_battle)
	
	spawn_player()
	spawn_enemy_placeholder()   # we'll add a real enemy later


func spawn_player():
	# Load the .glb model directly (not the player_character.tscn)
	var model_scene = preload("res://assets/characters/models/Sam/sam.glb")
	var model = model_scene.instantiate()
	player_spawn.add_child(model)
	# Play idle animation if available
	var anim_player = model.get_node_or_null("AnimationPlayer")
	if anim_player and anim_player.has_animation("idle"):
		anim_player.play("idle")

func spawn_enemy_placeholder():
	# Temporary: a coloured box so we can see something
	var mesh = MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.material = StandardMaterial3D.new()
	mesh.mesh.material.albedo_color = Color.GREEN
	enemy_spawn.add_child(mesh)
	mesh.position = Vector3(0, 0.5, 0)   # sit on the ground
	
		
func _on_end_battle():
	end_battle_button.disabled = true
	EventBus.battle_ended.emit("victory")
