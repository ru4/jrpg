class_name BattleScene
extends Node3D

var encounter_data: Dictionary = {}
var pending_data: Dictionary = {}

var combatant_models: Dictionary = {}       # id -> Node3D (root of the instantiated model)
var combatant_anim_players: Dictionary = {} # id -> AnimationPlayer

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


@onready var defend_button: Button = $UI/CommandMenu/DefendButton
@onready var item_button: Button = $UI/CommandMenu/ItemButton
@onready var item_menu: Panel = $UI/ItemMenu
@onready var item_buttons_container: VBoxContainer = $UI/ItemMenu/ItemButtons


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

	
	command_menu.visible = false
	target_menu.visible = false
	victory_panel.visible = false
	defeat_panel.visible = false

	end_battle_button.pressed.connect(_on_end_battle)
	attack_button.pressed.connect(_on_attack_pressed)
	defend_button.pressed.connect(_on_defend_pressed)
	item_button.pressed.connect(_on_item_pressed)
	
	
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
func _spawn_combatants(snapshots: Dictionary, parent: Node3D, is_player: bool) -> void:
	var ids = snapshots.keys()
	var offset_step = 2.0
	var start_offset = -(ids.size() - 1) * offset_step / 2.0
	var i = 0
	for id in ids:
		var snap = snapshots[id]
		var model_scene = snap.get("model", null)
		var model_root: Node3D

		if model_scene:
			model_root = model_scene.instantiate()
		else:
			# Fallback placeholder
			model_root = Node3D.new()
			var mesh = MeshInstance3D.new()
			mesh.mesh = BoxMesh.new()
			mesh.mesh.material = StandardMaterial3D.new()
			mesh.mesh.material.albedo_color = Color.GREEN if is_player else Color.RED
			model_root.add_child(mesh)

		model_root.position = Vector3(start_offset + i * offset_step, 0, 0)
		parent.add_child(model_root)
		combatant_models[id] = model_root

		# Find AnimationPlayer
		var anim = model_root.get_node_or_null("AnimationPlayer")
		if not anim:
			anim = model_root.find_child("AnimationPlayer", true, false)
		if anim:
			combatant_anim_players[id] = anim
			if anim.has_animation("idle"):
				anim.play("idle")

		i += 1
		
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

	# Clear old models
	for child in player_spawn.get_children():
		child.queue_free()
	for child in enemy_spawn_root.get_children():
		child.queue_free()
	combatant_models.clear()
	combatant_anim_players.clear()
	
	# Spawn new models
	_spawn_combatants(party, player_spawn, true)
	_spawn_combatants(enemies, enemy_spawn_root, false)

	# Rebuild status UI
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
	# Play attack animation on the attacker (if it exists)
	_play_animation(attacker_id, "attack1")
	# Play hit reaction on the target
	_play_animation(target_id, "hit2")

	# Update message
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
	
	# Play death animation (prefer "death", fallback "defeat")
	if combatant_anim_players.has(combatant_id):
		var anim: AnimationPlayer = combatant_anim_players[combatant_id]
		var anim_name = "death"
		if anim.has_animation(anim_name):
			anim.play(anim_name)
			# Hide the model after the animation finishes
			#var length = anim.get_animation(anim_name).length
			#get_tree().create_timer(length).timeout.connect(
				#func():
					#if combatant_id in combatant_models:
						#combatant_models[combatant_id].visible = false
			#)
			
	
	
	# Grey out UI labels, but DO NOT hide the mesh here
	if hero_labels.has(combatant_id):
		hero_labels[combatant_id].modulate = Color.RED
	elif enemy_labels.has(combatant_id):
		enemy_labels[combatant_id].modulate = Color.RED
	# The mesh will be hidden after its death animation plays (handled below)
	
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

func _on_defend_pressed():
	command_menu.visible = false
	EventBus.action_selected.emit(active_hero_id, "defend", "")
	

func _on_item_pressed():
	command_menu.visible = false
	item_menu.visible = true

	# Clear old item buttons
	for child in item_buttons_container.get_children():
		child.queue_free()

	# Show available items
	for item_id in GameState.inventory:
		var item_data = GameState.item_database[item_id]
		var btn = Button.new()
		btn.text = item_data.item_name + " x" + str(GameState.inventory[item_id])
		btn.pressed.connect(func():
			_on_item_selected(item_id)
		)
		item_buttons_container.add_child(btn)
		
func _on_item_selected(item_id: String):
	item_menu.visible = false
	# Auto‑target the active hero (in the future, add a target selector)
	EventBus.action_selected.emit(active_hero_id, "item", item_id)
	
		
func _on_target_selected(target_id: String):
	target_menu.visible = false
	EventBus.action_selected.emit(active_hero_id, "attack", target_id)

func _on_atb_progress_updated(combatant_id: String, progress: float):
	if hero_atb_bars.has(combatant_id):
		hero_atb_bars[combatant_id].value = progress
		

func _on_combatant_animation_trigger(combatant_id: String, animation_name: String):
	if combatant_anim_players.has(combatant_id):
		var anim = combatant_anim_players[combatant_id]
		if anim.has_animation(animation_name):
			anim.play(animation_name)
			
				
func _on_continue_pressed():
	victory_panel.visible = false
	EventBus.battle_ended.emit("victory")

func _on_retry_pressed():
	defeat_panel.visible = false
	EventBus.battle_ended.emit("defeat")

func _on_end_battle():
	end_battle_button.disabled = true
	EventBus.battle_ended.emit("victory")


func _play_animation(combatant_id: String, anim_name: String) -> void:
	if not combatant_anim_players.has(combatant_id):
		return
	var anim: AnimationPlayer = combatant_anim_players[combatant_id]
	if anim.has_animation(anim_name):
		anim.play(anim_name)
		

func _input(event):
	if event.is_action_pressed("ui_cancel"):
		# If any sub‑menu is open, return to the command menu
		if target_menu.visible or item_menu.visible:
			target_menu.visible = false
			item_menu.visible = false
			command_menu.visible = true
			
