class_name BattleScene
extends Node3D

var encounter_data: Dictionary = {}
var pending_data: Dictionary = {}

@onready var player_spawn: Node3D = $BattleField/PlayerSpawnPoints
@onready var enemy_spawn_root: Node3D = $BattleField/EnemySpawnPoints

@onready var heroes_status_container: VBoxContainer = $UI/StatusPanel/HeroesStatus
@onready var enemies_status_container: VBoxContainer = $UI/StatusPanel/EnemiesStatus

@onready var command_menu: Panel = $UI/CommandMenu
@onready var attack_button: Button = $UI/CommandMenu/AttackButton
@onready var target_menu: Panel = $UI/TargetMenu
@onready var target_buttons: VBoxContainer = $UI/TargetMenu/TargetButtons

@onready var victory_panel: Panel = $UI/VictoryPanel
@onready var hero_results_container: VBoxContainer = $UI/VictoryPanel/HeroResults
@onready var gold_label: Label = $UI/VictoryPanel/GoldEarned
@onready var continue_button: Button = $UI/VictoryPanel/ContinueButton

@onready var defeat_panel: Panel = $UI/DefeatPanel
@onready var retry_button: Button = $UI/DefeatPanel/RetryButton

@onready var message_label: Label = $UI/MessageLabel
@onready var end_battle_button: Button = $UI/EndBattleButton

# Cache snapshots for fast lookups
var party_snapshots: Dictionary = {}   # id -> snapshot
var enemy_snapshots: Dictionary = {}   # id -> snapshot
var hero_labels: Dictionary = {}
var enemy_labels: Dictionary = {}
var enemy_meshes: Dictionary = {}
var active_hero_id: String = ""

var hero_rows: Dictionary = {}

var hero_atb_bars: Dictionary = {}   # hero_id -> ProgressBar

func setup(data: Dictionary) -> void:
	pending_data = data

func _ready():
	encounter_data = pending_data
	pending_data = {}

	spawn_party()
	spawn_enemy_placeholders()

	command_menu.visible = false
	target_menu.visible = false
	victory_panel.visible = false
	defeat_panel.visible = false

	end_battle_button.pressed.connect(_on_end_battle)
	attack_button.pressed.connect(_on_attack_pressed)
	continue_button.pressed.connect(_on_continue_pressed)
	retry_button.pressed.connect(_on_retry_pressed)

	EventBus.damage_dealt.connect(_on_damage_dealt)
	EventBus.combatant_defeated.connect(_on_combatant_defeated)
	EventBus.battle_message.connect(_on_battle_message)
	EventBus.player_turn_ready.connect(_on_player_turn_ready)
	EventBus.combatant_snapshot_updated.connect(_on_combatant_snapshot_updated)
	EventBus.battle_initialized.connect(_on_battle_initialized)
	EventBus.battle_victory.connect(_on_battle_victory)
	EventBus.battle_defeat.connect(_on_battle_defeat)
	
	EventBus.atb_progress_updated.connect(_on_atb_progress_updated)

# ------------------------------------------------------------
# Spawn visuals
# ------------------------------------------------------------
func spawn_party():
	var party = GameState.party_members
	var offset_step = 3.0
	var start_offset = -(party.size() - 1) * offset_step / 2.0
	for i in range(party.size()):
		var hero_id = party[i]
		var model_scene = preload("res://assets/characters/models/Sam/sam.glb")   # to be customised per hero later
		var model = model_scene.instantiate()
		model.position = Vector3(start_offset + i * offset_step, 0, 0)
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

# ------------------------------------------------------------
# Generic row builder
# ------------------------------------------------------------
func _add_combatant_row(snapshot: Dictionary, is_player: bool) -> Label:
	var row = HBoxContainer.new()
	var name_label = Label.new()
	name_label.text = snapshot["name"]
	row.add_child(name_label)

	var hp_label = Label.new()
	hp_label.text = "HP: " + str(snapshot["current_hp"]) + "/" + str(snapshot["max_hp"])
	hp_label.name = "HP_" + snapshot["id"]
	row.add_child(hp_label)

	if is_player:
		var atb_bar = ProgressBar.new()
		atb_bar.show_percentage = false
		atb_bar.min_value = 0.0
		atb_bar.max_value = 1.0
		atb_bar.value = 0.0
		atb_bar.custom_minimum_size = Vector2(80, 6)
		# Wrap row + bar together
		var wrapper = VBoxContainer.new()
		wrapper.add_child(row)
		wrapper.add_child(atb_bar)
		heroes_status_container.add_child(wrapper)

		hero_labels[snapshot["id"]] = hp_label
		hero_atb_bars[snapshot["id"]] = atb_bar
		hero_rows[snapshot["id"]] = wrapper   # for highlighting
	else:
		enemies_status_container.add_child(row)
		enemy_labels[snapshot["id"]] = hp_label

	return hp_label
	
func _rebuild_hero_status(party: Dictionary):
	for child in heroes_status_container.get_children():
		child.queue_free()
	hero_labels.clear()
	hero_rows.clear()
	hero_atb_bars.clear()

	for hero_id in party:
		_add_combatant_row(party[hero_id], true)

func _rebuild_enemy_status(enemies: Dictionary):
	for child in enemies_status_container.get_children():
		child.queue_free()
	enemy_labels.clear()
	for enemy_id in enemies:
		_add_combatant_row(enemies[enemy_id], false)

# ------------------------------------------------------------
# EventBus callbacks
# ------------------------------------------------------------
func _on_battle_initialized(party: Dictionary, enemies: Dictionary):
	party_snapshots = party
	enemy_snapshots = enemies
	_rebuild_hero_status(party)
	_rebuild_enemy_status(enemies)

func _on_player_turn_ready(hero_snapshot: Dictionary, enemies: Dictionary):
	active_hero_id = hero_snapshot["id"]
	party_snapshots[active_hero_id] = hero_snapshot
	enemy_snapshots = enemies   # update with latest alive data

	# Update hero HP label and highlight
	for id in hero_labels:
		var snap = party_snapshots[id]
		hero_labels[id].text = "HP: " + str(snap["current_hp"]) + "/" + str(snap["max_hp"])
		#Highlight active row, keep others normal (or slightly dim if you like)
		hero_rows[id].modulate = Color.WHITE if id == active_hero_id else Color(1, 1, 1, 0.5)
	_rebuild_enemy_status(enemies)

func _on_combatant_snapshot_updated(snapshot: Dictionary):
	var id = snapshot["id"]
	# Update caches
	if id in party_snapshots:
		party_snapshots[id] = snapshot
	elif id in enemy_snapshots:
		enemy_snapshots[id] = snapshot

	# Update UI (HP for now, more fields later)
	if hero_labels.has(id):
		hero_labels[id].text = "HP: " + str(snapshot["current_hp"]) + "/" + str(snapshot["max_hp"])
	elif enemy_labels.has(id):
		enemy_labels[id].text = "HP: " + str(snapshot["current_hp"]) + "/" + str(snapshot["max_hp"])
		
func _on_battle_message(text: String):
	message_label.text = text
	if text == "Choose action" or text.ends_with("'s turn!"):
		command_menu.visible = true
	else:
		command_menu.visible = false
		target_menu.visible = false

func _on_damage_dealt(attacker_id: String, target_id: String, amount: int):
	var attacker_name = _get_display_name(attacker_id)
	var target_name = _get_display_name(target_id)
	if attacker_id in GameState.party_members:
		message_label.text = attacker_name + " dealt " + str(amount) + " damage to " + target_name + "!"
	else:
		message_label.text = target_name + " took " + str(amount) + " damage from " + attacker_name + "!"

func _get_display_name(id: String) -> String:
	if party_snapshots.has(id):
		return party_snapshots[id]["name"]
	elif enemy_snapshots.has(id):
		return enemy_snapshots[id]["name"]
	return id.capitalize()

func _on_combatant_defeated(combatant_id: String):
	message_label.text = _get_display_name(combatant_id) + " was defeated!"
	if enemy_meshes.has(combatant_id):
		enemy_meshes[combatant_id].visible = false
	# Grey out label
	if hero_labels.has(combatant_id):
		hero_labels[combatant_id].modulate = Color.RED
	elif enemy_labels.has(combatant_id):
		enemy_labels[combatant_id].modulate = Color.RED

func _on_battle_victory(exp_per_hero: Dictionary, total_gold: int):
	command_menu.visible = false
	target_menu.visible = false
	message_label.text = ""

	victory_panel.visible = true
	gold_label.text = "Gold: " + str(total_gold)

	for child in hero_results_container.get_children():
		child.queue_free()

	for hero_id in exp_per_hero:
		var data = exp_per_hero[hero_id]
		var label = Label.new()
		var hero_name = party_snapshots[hero_id]["name"]
		var text = hero_name + " +" + str(data["earned"]) + " EXP"
		if data["leveled_up"]:
			text += " → Level " + str(data["new_level"]) + "!"
		label.text = text
		hero_results_container.add_child(label)

func _on_battle_defeat():
	command_menu.visible = false
	target_menu.visible = false
	message_label.text = ""
	defeat_panel.visible = true

# ------------------------------------------------------------
# UI interaction
# ------------------------------------------------------------
func _on_attack_pressed():
	command_menu.visible = false
	target_menu.visible = true

	for child in target_buttons.get_children():
		child.queue_free()

	for enemy_id in enemy_labels:
		var btn = Button.new()
		btn.text = enemy_snapshots[enemy_id]["name"]
		btn.pressed.connect(func():
			_on_target_selected(enemy_id)
		)
		target_buttons.add_child(btn)

func _on_target_selected(target_id: String):
	target_menu.visible = false
	EventBus.action_selected.emit(active_hero_id, "attack", target_id)

func _on_atb_progress_updated(combatant_id: String, progress: float):
	if hero_atb_bars.has(combatant_id):
		hero_atb_bars[combatant_id].value = progress
		
		
func _on_continue_pressed():
	victory_panel.visible = false
	EventBus.battle_ended.emit("victory")

func _on_retry_pressed():
	defeat_panel.visible = false
	EventBus.battle_ended.emit("defeat")

func _on_end_battle():
	end_battle_button.disabled = true
	EventBus.battle_ended.emit("victory")
