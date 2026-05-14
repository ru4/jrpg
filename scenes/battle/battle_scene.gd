class_name BattleScene
extends Node3D

# ------------------------------------------------------------
# Scene references
# ------------------------------------------------------------
@onready var player_spawn: Node3D = $BattleField/PlayerSpawnPoints
@onready var enemy_spawn_root: Node3D = $BattleField/EnemySpawnPoints

# Status UI
@onready var heroes_status_container: VBoxContainer = $UI/StatusPanel/HeroesStatus
@onready var enemies_status_container: VBoxContainer = $UI/StatusPanel/EnemiesStatus

# Command menu
@onready var command_menu: Panel = $UI/CommandMenu
@onready var attack_button: Button = $UI/CommandMenu/AttackButton
@onready var defend_button: Button = $UI/CommandMenu/DefendButton
@onready var skills_button: Button = $UI/CommandMenu/SkillsButton
@onready var item_button: Button = $UI/CommandMenu/ItemButton

# Target menu (unified – two columns)
@onready var target_menu: Panel = $UI/TargetMenu
@onready var ally_targets: VBoxContainer = $UI/TargetMenu/HBoxContainer/AllyColumn
@onready var enemy_targets: VBoxContainer = $UI/TargetMenu/HBoxContainer/EnemyColumn

# Skill & item sub‑menus
@onready var skill_menu: Panel = $UI/SkillMenu
@onready var skill_buttons_container: VBoxContainer = $UI/SkillMenu/SkillButtons
@onready var item_menu: Panel = $UI/ItemMenu
@onready var item_buttons_container: VBoxContainer = $UI/ItemMenu/ItemButtons

# Victory / Defeat
@onready var victory_panel: Panel = $UI/VictoryPanel
@onready var hero_results_container: VBoxContainer = $UI/VictoryPanel/HeroResults
@onready var gold_label: Label = $UI/VictoryPanel/GoldEarned
@onready var continue_button: Button = $UI/VictoryPanel/ContinueButton
@onready var defeat_panel: Panel = $UI/DefeatPanel
@onready var retry_button: Button = $UI/DefeatPanel/RetryButton

@onready var message_label: Label = $UI/MessageLabel
@onready var end_battle_button: Button = $UI/EndBattleButton

# ------------------------------------------------------------
# Internal state
# ------------------------------------------------------------
var pending_action_state: Dictionary = {
	"damages": {},          # target_id -> total damage
	"defeats": [],          # combatant IDs that died
	"snapshots": {}         # id -> snapshot
}

var party_snapshots: Dictionary = {}          # id -> snapshot
var enemy_snapshots: Dictionary = {}           # id -> snapshot
var active_hero_id: String = ""

# UI cache
var hero_labels: Dictionary = {}               # id -> HP Label
var enemy_labels: Dictionary = {}              # id -> HP Label
var hero_rows: Dictionary = {}                 # id -> wrapper VBox (for highlighting)
var hero_atb_bars: Dictionary = {}             # id -> ProgressBar

var hero_resource_labels: Dictionary = {}   # id -> Label (only for the resource that applies)


# 3D model cache
var combatant_models: Dictionary = {}          # id -> Node3D
var combatant_anim_players: Dictionary = {}    # id -> AnimationPlayer

# Skill list for current turn (array of {"skill": SkillData, "affordable": bool})
var current_skills: Array = []

# Damage pending for animation sequence
var animation_sequence_running: bool = false

# Target menu type constants
const TARGET_ENEMY = 0
const TARGET_ALLY  = 1

# ------------------------------------------------------------
# Setup
# ------------------------------------------------------------

func _ready():
	
	# Hide all menus
	command_menu.visible = false
	target_menu.visible = false
	skill_menu.visible = false
	item_menu.visible = false
	victory_panel.visible = false
	defeat_panel.visible = false

	# Button connections
	attack_button.pressed.connect(_on_attack_pressed)
	defend_button.pressed.connect(_on_defend_pressed)
	skills_button.pressed.connect(_on_skills_pressed)
	item_button.pressed.connect(_on_item_pressed)
	continue_button.pressed.connect(_on_continue_pressed)
	retry_button.pressed.connect(_on_retry_pressed)
	end_battle_button.pressed.connect(_on_end_battle)

	# EventBus connections
	EventBus.damage_dealt.connect(_on_damage_dealt)
	EventBus.combatant_defeated.connect(_on_combatant_defeated)
	EventBus.battle_event.connect(_on_battle_event)
	EventBus.player_turn_ready.connect(_on_player_turn_ready)
	EventBus.combatant_snapshot_updated.connect(_on_combatant_snapshot_updated)
	EventBus.battle_initialized.connect(_on_battle_initialized)
	EventBus.battle_victory.connect(_on_battle_victory)
	EventBus.battle_defeat.connect(_on_battle_defeat)
	EventBus.atb_progress_updated.connect(_on_atb_progress_updated)

	EventBus.attack_hit.connect(_on_attack_hit)


# ------------------------------------------------------------
# Spawning models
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

		model_root = model_scene.instantiate()
	

		
		model_root.position = Vector3(start_offset + i * offset_step, 0, 0)
		parent.add_child(model_root)
		combatant_models[id] = model_root

		# Swap mesh if an override PackedScene exists
		_apply_outfit_override(model_root, snap)
		# else no override – use the default model

		# Register with the battle camera (if present)
		var cam = get_node_or_null("BattleCamera") as BattleCamera
		if cam:
			cam.register_target(id, model_root)


		var anim = model_root.get_node_or_null("AnimationPlayer")
		if not anim:
			anim = model_root.find_child("AnimationPlayer", true, false)
		if anim:
			combatant_anim_players[id] = anim
			if anim.has_animation("idle_battle"):
				anim.play("idle_battle")
		i += 1


## If the snapshot specifies an outfit scene, replace the body mesh on the model.
func _apply_outfit_override(model_root: Node3D, snapshot: Dictionary) -> void:
	var outfit_scene: PackedScene = snapshot.get("outfit", null)
	if not outfit_scene:
		return

	var temp_instance = outfit_scene.instantiate()
	var old_body = model_root.get_node_or_null("Armature/Skeleton3D/BodyMesh") as MeshInstance3D
	var new_body = temp_instance.get_node_or_null("Armature/Skeleton3D/BodyMesh") as MeshInstance3D

	if old_body and new_body:
		old_body.mesh = new_body.mesh
	else:
		push_warning("Outfit swap failed for %s (old_mesh=%s, new_mesh=%s)" % [snapshot["id"], old_body, new_body])

	temp_instance.queue_free()

# ------------------------------------------------------------
# UI builders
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
		var wrapper = VBoxContainer.new()
		wrapper.add_child(row)
		wrapper.add_child(atb_bar)
		heroes_status_container.add_child(wrapper)

		hero_labels[snapshot["id"]] = hp_label
		hero_atb_bars[snapshot["id"]] = atb_bar
		hero_rows[snapshot["id"]] = wrapper
		
		# Add resource label if applicable
		var resource_label: Label = null
		if snapshot["max_mp"] > 0:
			resource_label = Label.new()
			resource_label.text = "MP: " + str(snapshot["current_mp"]) + "/" + str(snapshot["max_mp"])
			resource_label.modulate = Color.DODGER_BLUE
		elif snapshot["max_stamina"] > 0:
			resource_label = Label.new()
			resource_label.text = "SP: " + str(snapshot["current_stamina"]) + "/" + str(snapshot["max_stamina"])
			resource_label.modulate = Color.GREEN
		elif snapshot["max_ammo"] > 0:
			resource_label = Label.new()
			resource_label.text = "Ammo: " + str(snapshot["current_ammo"]) + "/" + str(snapshot["max_ammo"])
			resource_label.modulate = Color.GOLD

		if resource_label:
			resource_label.add_theme_font_size_override("font_size", 10)
			wrapper.add_child(resource_label)
			hero_resource_labels[snapshot["id"]] = resource_label
			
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
	hero_resource_labels.clear()
	for hero_id in party:
		_add_combatant_row(party[hero_id], true)

func _rebuild_enemy_status(enemies: Dictionary):
	for child in enemies_status_container.get_children():
		child.queue_free()
	enemy_labels.clear()
	for enemy_id in enemies:
		_add_combatant_row(enemies[enemy_id], false)

# ------------------------------------------------------------
# Unified target menu
# ------------------------------------------------------------
func _open_target_menu(target_type: int, action_data: Dictionary):
	target_menu.visible = true

	for child in ally_targets.get_children():
		child.queue_free()
	for child in enemy_targets.get_children():
		child.queue_free()

	if target_type == TARGET_ALLY:
		for hero_id in party_snapshots:
			var snap = party_snapshots[hero_id]
			if not snap["is_alive"]:
				continue
			var btn = Button.new()
			btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
			btn.text = snap["name"]
			btn.pressed.connect(func(): _on_target_selected(hero_id, action_data))
			ally_targets.add_child(btn)

	if target_type == TARGET_ENEMY:
		for enemy_id in enemy_snapshots:
			var snap = enemy_snapshots[enemy_id]
			if not snap["is_alive"]:
				continue
			var btn = Button.new()
			btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
			btn.text = snap["name"]
			btn.pressed.connect(func(): _on_target_selected(enemy_id, action_data))
			enemy_targets.add_child(btn)

func _on_target_selected(target_id: String, action_data: Dictionary):
	SFXManager.play_menu_click()
	target_menu.visible = false
	action_data["target_ids"] = [target_id]

	EventBus.atb_pause.emit(false)
	EventBus.action_selected.emit(active_hero_id, action_data)

# ------------------------------------------------------------
# Battle event handler (replaces old _on_battle_message)
# ------------------------------------------------------------
func _on_battle_event(meta: Dictionary):
	if animation_sequence_running:
		return

	var msg_type = meta.get("type", "notification")

	match msg_type:
		"action":
			var text = _build_action_text(meta)
			_start_action_sequence(text, meta)


		"intro":
			var ids = meta["enemy_ids"]
			var names = []
			for id in ids:
				names.append(_get_display_name(id))
			message_label.text = _build_intro_message(names)
			command_menu.visible = false

		_:   # notification etc.
			message_label.text = meta.get("text", "")
			command_menu.visible = false
			
# ------------------------------------------------------------
# Animation sequencing
# ------------------------------------------------------------
func _start_action_sequence(message: String, meta: Dictionary):
	animation_sequence_running = true

	# Clear all pending action results for this new sequence
	pending_action_state["damages"].clear()
	pending_action_state["defeats"].clear()
	pending_action_state["snapshots"].clear()

	# Store target IDs from the event meta (works for both player and enemy)
	pending_action_state["target_ids"] = meta.get("target_ids", [])

	message_label.text = message
	command_menu.visible = false

	var attacker_id = meta["attacker_id"]
	var target_ids = meta.get("target_ids", [])
	var action_type = meta["action_type"]

	# Attacker animation
	var attacker_anim = _get_anim_for_action(action_type)
	_play_animation(attacker_id, attacker_anim)
	await _wait_for_animation(attacker_id, attacker_anim)

	# Target hit animation (only for offensive actions)
	if target_ids.size() > 0 and action_type in ["skill"]:
		for tid in target_ids:
			_play_animation(tid, "hit2")
		await _wait_for_animation(target_ids[-1], "hit2")

	# Show damage message (if any)
	var dmg_dict: Dictionary = pending_action_state["damages"]
	if dmg_dict.size() > 0:
		var lines = []
		for tgt_id in dmg_dict:
			lines.append(_get_display_name(tgt_id) + " took " + str(dmg_dict[tgt_id]) + " damage")
		message_label.text = " and ".join(lines)
		dmg_dict.clear()

	# Play death animations for every defeated combatant
	var defeats: Array = pending_action_state["defeats"]
	if defeats.size() > 0:
		for id in defeats:
			_play_defeat_animation(id)
		# _wait_for_animation(defeats[-1], "death")
		defeats.clear()

	# Apply all buffered snapshot updates now (HP bars, resource bars, etc.)
	var snaps: Dictionary = pending_action_state["snapshots"]
	if snaps.size() > 0:
		for id in snaps:
			_apply_snapshot_hp_ui(id, snaps[id])
			_apply_snapshot_resources_ui(id, snaps[id])
		snaps.clear()

	animation_sequence_running = false
	pending_action_state["target_ids"].clear()
	EventBus.action_sequence_complete.emit()

func _get_anim_for_action(action_type: String) -> String:
	match action_type:
		"attack": return "attack1"
		"skill":  return "attack1"   # or "spell" if available
		"defend": return "attack1"
		"item":   return "attack1"
		_:        return "idle_battle"

func _wait_for_animation(combatant_id: String, anim_name: String) -> void:
	var length = _get_animation_length(combatant_id, anim_name)
	if length > 0:
		await get_tree().create_timer(length).timeout

func _get_animation_length(combatant_id: String, anim_name: String) -> float:
	if combatant_anim_players.has(combatant_id):
		var anim = combatant_anim_players[combatant_id]
		if anim.has_animation(anim_name):
			return anim.get_animation(anim_name).length
	return 0.0

# ------------------------------------------------------------
# EventBus callbacks (stat updates, defeat, etc.)
# ------------------------------------------------------------
func _on_attack_hit():
	
	# Play hit animations on all targets
	var target_ids = pending_action_state.get("target_ids", [])
	for tid in target_ids:
		_play_animation(tid, "hit2")
	# Sound is already played by the trigger
	
func _on_battle_initialized(party: Dictionary, enemies: Dictionary):
	party_snapshots = party
	enemy_snapshots = enemies

	for child in player_spawn.get_children():
		child.queue_free()
	for child in enemy_spawn_root.get_children():
		child.queue_free()
	combatant_models.clear()
	combatant_anim_players.clear()

	var cam = get_node_or_null("BattleCamera") as BattleCamera
	if cam:
		cam.targets.clear()
		
	_spawn_combatants(party, player_spawn, true)
	_spawn_combatants(enemies, enemy_spawn_root, false)

	_rebuild_hero_status(party)
	_rebuild_enemy_status(enemies)

func _on_player_turn_ready(hero_snapshot: Dictionary, enemies: Dictionary, skills: Array):
	SFXManager.play_menu_open()
	active_hero_id = hero_snapshot["id"]
	party_snapshots[active_hero_id] = hero_snapshot
	enemy_snapshots = enemies
	current_skills = skills

	# --- Show turn message ---
	message_label.text = _get_display_name(active_hero_id) + "'s turn!"

	# --- Update hero HP / resource labels (like before) ---
	for id in hero_rows:
		hero_rows[id].modulate = Color.WHITE if id == active_hero_id else Color(1, 1, 1, 0.5)


	# --- Show command menu & pause ATB ---
	command_menu.visible = true
	target_menu.visible = false
	skill_menu.visible = false
	item_menu.visible = false
	EventBus.atb_pause.emit(true)

func _on_combatant_snapshot_updated(snapshot: Dictionary):
	var id = snapshot["id"]
	if id in party_snapshots: party_snapshots[id] = snapshot
	elif id in enemy_snapshots: enemy_snapshots[id] = snapshot

	# Resources should update instantly

	# HP changes are buffered during an animation sequence
	if animation_sequence_running:
		pending_action_state["snapshots"][id] = snapshot
		return

	# If not mid‑animation, apply immediately	
	_apply_snapshot_hp_ui(id, snapshot)
	_apply_snapshot_resources_ui(id, snapshot)


		
func _on_damage_dealt(target_id: String, amount: int):
	# Store for later (shown during animation sequence)
	var dmg_dict: Dictionary = pending_action_state["damages"]
	dmg_dict[target_id] = dmg_dict.get(target_id, 0) + amount

func _on_combatant_defeated(combatant_id: String):
	# If we're mid‑action, store the ID for later
	if animation_sequence_running:
		pending_action_state["defeats"].append(combatant_id)
		return
	_play_defeat_animation(combatant_id)
	
	
func _on_battle_victory(exp_per_hero: Dictionary, total_gold: int):
	if animation_sequence_running:
		await EventBus.action_sequence_complete
	_show_victory(exp_per_hero, total_gold)

func _on_battle_defeat():
	if animation_sequence_running:
		await EventBus.action_sequence_complete
	_show_defeat()

func _show_victory(exp_per_hero: Dictionary, total_gold: int):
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
			var stat_changes = data.get("stat_changes", {})
			if stat_changes.size() > 0:
				var stat_texts = []
				for stat_name in stat_changes:
					var delta = stat_changes[stat_name]
					var abbr = stat_name.replace("_", " ").capitalize()
					stat_texts.append(abbr + " +" + str(delta))
				text += " (" + ", ".join(stat_texts) + ")"
			# New skills
			var new_skills = data.get("new_skills", [])
			if new_skills.size() > 0:
				text += "\n  New skill: "
				var skill_names = []
				for s in new_skills:
					skill_names.append(s["skill_name"])
				text += ", ".join(skill_names)
		label.text = text
		hero_results_container.add_child(label)
		

func _show_defeat():
	command_menu.visible = false
	target_menu.visible = false
	message_label.text = ""
	defeat_panel.visible = true
	
	
func _on_atb_progress_updated(combatant_id: String, progress: float):
	if hero_atb_bars.has(combatant_id):
		hero_atb_bars[combatant_id].value = progress

# ------------------------------------------------------------
# UI actions (buttons)
# ------------------------------------------------------------
func _on_attack_pressed():
	SFXManager.play_menu_click()
	command_menu.visible = false
	var action_data = { "type": "attack" }
	_open_target_menu(TARGET_ENEMY, action_data)

func _on_defend_pressed():
	SFXManager.play_menu_click()
	command_menu.visible = false
	var action_data = { "type": "defend" }
	EventBus.atb_pause.emit(false)             
	EventBus.action_selected.emit(active_hero_id, action_data)

func _on_skills_pressed():
	SFXManager.play_menu_click()
	command_menu.visible = false
	skill_menu.visible = true
	for child in skill_buttons_container.get_children():
		child.queue_free()

	for info in current_skills:
		var skill: SkillData = info["skill"]
		var affordable: bool = info["affordable"]

		var btn = Button.new()
		btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		btn.text = skill.skill_name + " (" + skill.resource_type + ": " + str(skill.resource_cost) + ")"
		btn.disabled = not affordable
		if not affordable:
			btn.modulate = Color.DIM_GRAY
		btn.pressed.connect(func(): _on_skill_selected(skill))
		skill_buttons_container.add_child(btn)

func _on_skill_selected(skill: SkillData):
	SFXManager.play_menu_click()
	skill_menu.visible = false
	var action_data = {
		"type": "skill", 
		"skill_id": skill.skill_id,
		"skill_name": skill.skill_name 
	}

	match skill.target_type:
		"self", "all_enemies", "all_allies":
			action_data["target_ids"] = _collect_target_ids(skill.target_type)
			EventBus.atb_pause.emit(false)
			EventBus.action_selected.emit(active_hero_id, action_data)

		_:   # single_enemy, single_ally
			if skill.target_type == "single_ally":
				_open_target_menu(TARGET_ALLY, action_data)
			else:
				_open_target_menu(TARGET_ENEMY, action_data)
				
	
func _on_item_pressed():
	SFXManager.play_menu_click()
	command_menu.visible = false
	item_menu.visible = true
	for child in item_buttons_container.get_children():
		child.queue_free()
	for item_id in GameState.inventory:
		var item_data = GameState.item_database[item_id]
		var btn = Button.new()
		btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		btn.text = item_data.item_name + " x" + str(GameState.inventory[item_id])
		btn.pressed.connect(func(): _on_item_selected(item_id))
		item_buttons_container.add_child(btn)

func _on_item_selected(item_id: String):
	SFXManager.play_menu_click()
	item_menu.visible = false
	var item_data = GameState.item_database[item_id]
	var action_data = {
		"type": "item",
		"item_id": item_id,
		"item_name": item_data.item_name 
	}
	match item_data.target_type:
		"self", "all_enemies", "all_allies":
			action_data["target_ids"] = _collect_target_ids(item_data.target_type)
			EventBus.atb_pause.emit(false)
			EventBus.action_selected.emit(active_hero_id, action_data)
		_:   # single_enemy or single_ally
			if item_data.target_type == "single_ally":
				_open_target_menu(TARGET_ALLY, action_data)
			else:
				_open_target_menu(TARGET_ENEMY, action_data)
				
# ------------------------------------------------------------
# Helpers
# ------------------------------------------------------------
# ------------------------------------------------------------
# Apply a single snapshot to the UI (HP bars, resource labels)
# ------------------------------------------------------------
func _collect_target_ids(target_type: String) -> Array:
	match target_type:
		"self":
			return [active_hero_id]
		"all_enemies":
			var ids = []
			for enemy_id in enemy_snapshots:
				if enemy_snapshots[enemy_id]["is_alive"]:
					ids.append(enemy_id)
			return ids
		"all_allies":
			var ids = []
			for hero_id in party_snapshots:
				if party_snapshots[hero_id]["is_alive"]:
					ids.append(hero_id)
			return ids
	return []

func _apply_snapshot_resources_ui(id: String, snapshot: Dictionary):
	"""Update resource labels immediately (MP, Stamina, Ammo)."""
	if not hero_resource_labels.has(id):
		return
	var label = hero_resource_labels[id]
	if snapshot["max_mp"] > 0:
		label.text = "MP: " + str(snapshot["current_mp"]) + "/" + str(snapshot["max_mp"])
	elif snapshot["max_stamina"] > 0:
		label.text = "SP: " + str(snapshot["current_stamina"]) + "/" + str(snapshot["max_stamina"])
	elif snapshot["max_ammo"] > 0:
		label.text = "Ammo: " + str(snapshot["current_ammo"]) + "/" + str(snapshot["max_ammo"])

func _apply_snapshot_hp_ui(id: String, snapshot: Dictionary):
	"""Update HP labels (deferred until after animations)."""
	if hero_labels.has(id):
		hero_labels[id].text = "HP: " + str(snapshot["current_hp"]) + "/" + str(snapshot["max_hp"])
	elif enemy_labels.has(id):
		enemy_labels[id].text = "HP: " + str(snapshot["current_hp"]) + "/" + str(snapshot["max_hp"])

	# If HP is 0, also apply defeat UI changes immediately (greying out, etc.)
	if snapshot["current_hp"] <= 0:
		_apply_snapshot_defeat_ui(id)


func _apply_snapshot_defeat_ui(id: String):
		# Grey out UI labels
	if hero_labels.has(id):
		hero_labels[id].modulate = Color.RED
	elif enemy_labels.has(id):
		enemy_labels[id].modulate = Color.RED


func _build_intro_message(names: Array) -> String:
	var count = names.size()
	if count == 1:
		return "A " + names[0] + " appears!"
	elif count == 2:
		return names[0] + " and " + names[1] + " appear!"
	else:
		return "Wild " + ", ".join(names.slice(0, -1)) + " and " + names[-1] + " appear!"

func _build_action_text(meta: Dictionary) -> String:
	var attacker_name = _get_display_name(meta["attacker_id"])
	var target_ids = meta.get("target_ids", [])
	var target_names = []
	for tid in target_ids:
		target_names.append(_get_display_name(tid))
	var targets_text = ", ".join(target_names)

	match meta["action_type"]:
		"attack":
			return attacker_name + " attacks " + targets_text + "!"
		"defend":
			return attacker_name + " defends!"
		"skill":
			var label = meta.get("label", "a skill")
			return attacker_name + " uses " + label + " on " + targets_text + "!"
		"item":
			var label = meta.get("label", "an item")
			return attacker_name + " uses " + label + " on " + targets_text + "!"
	return ""
		
func _get_display_name(id: String) -> String:
	if party_snapshots.has(id):
		return party_snapshots[id]["name"]
	elif enemy_snapshots.has(id):
		return enemy_snapshots[id]["name"]
	return id.capitalize()

func _play_animation(combatant_id: String, anim_name: String) -> void:
	if combatant_anim_players.has(combatant_id):
		var anim: AnimationPlayer = combatant_anim_players[combatant_id]
		if anim.has_animation(anim_name):
			anim.play(anim_name)

func _play_defeat_animation(combatant_id: String):
	if combatant_anim_players.has(combatant_id):
		var anim: AnimationPlayer = combatant_anim_players[combatant_id]
		var anim_name = "death"
		if anim.has_animation(anim_name):
			anim.play(anim_name)
		
# ------------------------------------------------------------
# Cancel (Esc) behaviour
# ------------------------------------------------------------
func _input(event):
	if event.is_action_pressed("ui_cancel"):
		if target_menu.visible or skill_menu.visible or item_menu.visible:
			target_menu.visible = false
			skill_menu.visible = false
			item_menu.visible = false
			command_menu.visible = true

# ------------------------------------------------------------
# Buttons that end the battle (debug / victory)
# ------------------------------------------------------------
func _on_continue_pressed():
	victory_panel.visible = false
	EventBus.battle_ended.emit("victory")

func _on_retry_pressed():
	defeat_panel.visible = false
	EventBus.battle_ended.emit("defeat")

func _on_end_battle():
	end_battle_button.disabled = true
	EventBus.battle_ended.emit("victory")
