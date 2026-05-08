class_name BattleScene
extends Node3D

var encounter_data: Dictionary = {}
var pending_data: Dictionary = {}

@onready var player_spawn: Marker3D = $BattleField/PlayerSpawnPoints/PlayerMarker
@onready var enemy_spawn_root: Node3D = $BattleField/EnemySpawnPoints

# Status panel
@onready var hero_hp_label: Label = $UI/StatusPanel/HeroStatus/HeroHPLabel
@onready var enemies_status_container: VBoxContainer = $UI/StatusPanel/EnemiesStatus

# Menus
@onready var command_menu: Panel = $UI/CommandMenu
@onready var attack_button: Button = $UI/CommandMenu/AttackButton
@onready var target_menu: Panel = $UI/TargetMenu
@onready var target_buttons: VBoxContainer = $UI/TargetMenu/TargetButtons

@onready var message_label: Label = $UI/MessageLabel
@onready var end_battle_button: Button = $UI/EndBattleButton

var hero_max_hp: int = 200
var enemy_labels: Dictionary = {}      # id -> HP Label
var enemy_meshes: Dictionary = {}      # id -> MeshInstance3D

func setup(data: Dictionary) -> void:
	pending_data = data

func _ready():
	encounter_data = pending_data
	pending_data = {}

	spawn_player()
	spawn_enemy_placeholders()

	command_menu.visible = false
	target_menu.visible = false

	end_battle_button.pressed.connect(_on_end_battle)
	attack_button.pressed.connect(_on_attack_pressed)

	EventBus.damage_dealt.connect(_on_damage_dealt)
	EventBus.combatant_defeated.connect(_on_combatant_defeated)
	EventBus.battle_message.connect(_on_battle_message)
	EventBus.player_turn_ready.connect(_on_player_turn_ready)
	EventBus.combatant_hp_updated.connect(_on_combatant_hp_updated)
	EventBus.battle_initialized.connect(_on_battle_initialized)

func spawn_player():
	var model_scene = preload("res://assets/characters/models/Sam/sam.glb")
	var model = model_scene.instantiate()
	player_spawn.add_child(model)
	var anim_player = model.get_node_or_null("AnimationPlayer")
	if anim_player and anim_player.has_animation("idle"):
		anim_player.play("idle")

func spawn_enemy_placeholders():
	var enemy_names = encounter_data.get("enemies", [])
	var offset_step = 2.0
	var start_offset = -(enemy_names.size() - 1) * offset_step / 2.0
	for i in range(enemy_names.size()):
		var mesh = MeshInstance3D.new()
		mesh.mesh = BoxMesh.new()
		var mat = StandardMaterial3D.new()
		mat.albedo_color = Color.GREEN if i == 0 else Color.RED
		mesh.mesh.material = mat
		mesh.position = Vector3(start_offset + i * offset_step, 0.5, 0)
		enemy_spawn_root.add_child(mesh)
		enemy_meshes[enemy_names[i]] = mesh

# ------------------------------------------------------------------
# Shared helper – rebuild the entire enemy status panel
# ------------------------------------------------------------------
func _rebuild_enemy_status(enemies: Dictionary) -> void:
	# Clear previous
	for child in enemies_status_container.get_children():
		child.queue_free()
	enemy_labels.clear()

	for enemy_id in enemies:
		var e = enemies[enemy_id]
		var row = HBoxContainer.new()

		var name_label = Label.new()
		name_label.text = enemy_id
		row.add_child(name_label)

		var hp_label = Label.new()
		hp_label.text = "HP: " + str(e["current_hp"]) + "/" + str(e["max_hp"])
		hp_label.name = "HP_" + enemy_id
		row.add_child(hp_label)

		enemies_status_container.add_child(row)
		enemy_labels[enemy_id] = hp_label

# ------------------------------------------------------------------
# EventBus callbacks
# ------------------------------------------------------------------
func _on_battle_initialized(hero_hp: int, hero_max_hp: int, enemies: Dictionary):
	hero_max_hp = hero_max_hp
	hero_hp_label.text = "HP: " + str(hero_hp) + "/" + str(hero_max_hp)
	_rebuild_enemy_status(enemies)

func _on_player_turn_ready(data: Dictionary):
	hero_max_hp = data["hero_max_hp"]
	hero_hp_label.text = "HP: " + str(data["hero_hp"]) + "/" + str(hero_max_hp)
	_rebuild_enemy_status(data["enemies"])

func _on_combatant_hp_updated(combatant_id: String, current_hp: int, max_hp: int):
	if combatant_id == "hero":
		hero_hp_label.text = "HP: " + str(current_hp) + "/" + str(hero_max_hp)
	elif enemy_labels.has(combatant_id):
		enemy_labels[combatant_id].text = "HP: " + str(current_hp) + "/" + str(max_hp)

func _on_battle_message(text: String):
	message_label.text = text
	if text == "Choose action":
		command_menu.visible = true
	else:
		command_menu.visible = false
		target_menu.visible = false

func _on_damage_dealt(target_id: String, amount: int):
	if target_id == "hero":
		message_label.text = "Hero took " + str(amount) + " damage!"
	else:
		message_label.text = target_id + " took " + str(amount) + " damage!"

func _on_combatant_defeated(combatant_id: String):
	message_label.text = combatant_id + " was defeated!"
	if enemy_meshes.has(combatant_id):
		enemy_meshes[combatant_id].visible = false

# ------------------------------------------------------------------
# UI interaction
# ------------------------------------------------------------------
func _on_attack_pressed():
	command_menu.visible = false
	target_menu.visible = true

	# Build target buttons from currently alive enemies (enemy_labels keys)
	for child in target_buttons.get_children():
		child.queue_free()
	for enemy_id in enemy_labels:
		var btn = Button.new()
		btn.text = enemy_id
		btn.pressed.connect(func():
			_on_target_selected(enemy_id)
		)
		target_buttons.add_child(btn)

func _on_target_selected(target_id: String):
	target_menu.visible = false
	EventBus.action_selected.emit("hero", "attack", target_id)

func _on_end_battle():
	end_battle_button.disabled = true
	EventBus.battle_ended.emit("victory")
