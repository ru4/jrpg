extends Node

var combatants: Dictionary = {}         # id -> { stats, is_player, is_alive }
var atb_timers: Dictionary = {}         # id -> float 0..1
var turn_queue: Array = []              # ids ready to act
var active_combatant_id: String = ""
var battle_active: bool = false
var enemies: Array = []                 # ordered enemy ids (for message building)

@export var atb_base_speed: float = 0.5

func _ready():
	EventBus.battle_started.connect(_on_battle_started)
	EventBus.action_selected.connect(_on_action_selected)
	EventBus.battle_ended.connect(_on_battle_ended)

# ------------------------------------------------------------
# Snapshot helper
# ------------------------------------------------------------
func _snapshot(id: String) -> Dictionary:
	var c = combatants[id]
	var st: CombatantStats = c["stats"]
	return {
		"id": id,
		"name": st.name if st.name != "Unknown" else id.capitalize(),
		"current_hp": st.current_hp,
		"max_hp": st.max_hp,
		"is_player": c["is_player"],
		"is_alive": c["is_alive"],
		 "model": st.model  
	}

func _snapshot_dict(ids: Array) -> Dictionary:
	var dict = {}
	for id in ids:
		dict[id] = _snapshot(id)
	return dict

# ------------------------------------------------------------
# Init
# ------------------------------------------------------------
func _on_battle_started(encounter_data: Dictionary):
	battle_active = false

	combatants.clear()
	atb_timers.clear()
	turn_queue.clear()
	enemies.clear()

	# Party
	for hero_id in GameState.get_alive_heroes():
		var stats = GameState.hero_stats[hero_id]
		combatants[hero_id] = {
			"stats": stats,
			"is_player": true,
			"is_alive": true
		}
		atb_timers[hero_id] = 0.0

	# Enemies
	for enemy_name in encounter_data["enemies"]:
		var stats_path = "res://resources/battle/" + enemy_name + "_stats.tres"
		var enemy_stats: CombatantStats = load(stats_path)
		combatants[enemy_name] = {
			"stats": enemy_stats,
			"is_player": false,
			"is_alive": true
		}
		atb_timers[enemy_name] = 0.0
		enemies.append(enemy_name)

	await SceneDirector.load_battle(encounter_data)

	_emit_battle_initialized()

	EventBus.battle_message.emit(_intro_message(encounter_data["enemies"]))
	battle_active = true

# ------------------------------------------------------------
# ATB loop
# ------------------------------------------------------------
func _process(delta):
	if not battle_active:
		return

	for id in combatants:
		if not combatants[id]["is_alive"]:
			continue
		if id == active_combatant_id:      # ← pause while acting
			continue
			
		var speed_stat = combatants[id]["stats"].speed
		var new_progress = atb_timers[id] + atb_base_speed * (speed_stat / 20.0) * delta
		atb_timers[id] = new_progress

		# Emit ATB progress for visible combatants (heroes only here)
		if combatants[id]["is_player"]:
			EventBus.atb_progress_updated.emit(id, new_progress)

		if new_progress >= 1.0 and id not in turn_queue:
			turn_queue.append(id)
			

	while turn_queue.size() > 0 and active_combatant_id == "":
		var next_id = turn_queue.pop_front()
		if not combatants[next_id]["is_alive"]:
			continue
		_start_turn(next_id)   # handles ATB reset, signal, and turn logic
		

# ------------------------------------------------------------
# Turn handling
# ------------------------------------------------------------
func _player_turn(hero_id: String):
	EventBus.battle_message.emit(_snapshot(hero_id)["name"] + "'s turn!")
	EventBus.player_turn_ready.emit(
		_snapshot(hero_id),
		_get_alive_snapshots(enemies)   # only alive enemies
	)

func _enemy_turn(enemy_id: String):
	var alive_heroes = []
	for id in combatants:
		if combatants[id]["is_player"] and combatants[id]["is_alive"]:
			alive_heroes.append(id)
	if alive_heroes.size() > 0:
		var target = alive_heroes[randi() % alive_heroes.size()]
		_execute_action(enemy_id, "attack", target)
		_end_current_turn()
		
func _on_action_selected(combatant_id: String, action: String, target_id: String):
	if combatant_id != active_combatant_id:
		return

	# Execute the action (this may modify stats, emit signals)
	_execute_action(combatant_id, action, target_id)

	# End the current turn after the action is fully resolved
	_end_current_turn()

func _execute_action(user_id: String, action: String, target_id: String):
	match action:
		"attack":
			_action_attack(user_id, target_id)
		"defend":
			_action_defend(user_id)
		"item":
			_action_item(user_id, target_id)
		# "magic", "item", etc. — add more here later
		_:
			push_warning("Unknown action: " + action)


func _start_turn(combatant_id: String):
	# Clear defending flag from previous round (if any)
	combatants[combatant_id].erase("defending")
	
	active_combatant_id = combatant_id
	atb_timers[combatant_id] = 0.0
	if combatants[combatant_id]["is_player"]:
		EventBus.atb_progress_updated.emit(combatant_id, 0.0)
		_player_turn(combatant_id)
	else:
		# Enemy turn: brief delay then act
		await get_tree().create_timer(1.0).timeout
		if battle_active and combatants[combatant_id]["is_alive"]:
			_enemy_turn(combatant_id)
			
func _end_current_turn():
	# Brief pause so the player can see the last message
	await get_tree().create_timer(1.0).timeout
	# Clean up defending flag and release the active combatant
	if active_combatant_id != "":
		active_combatant_id = ""
		
		
					
# ------------------------------------------------------------
# Combat resolution
# ------------------------------------------------------------
func _apply_damage(attacker_id: String, defender_id: String, damage: int):
	# Halve damage if defending
	if combatants[defender_id].get("defending", false):
		damage = max(1, damage / 2)

	var def = combatants[defender_id]["stats"]
	def.current_hp -= damage

	# Emit the damage event (for message display)
	EventBus.damage_dealt.emit(attacker_id, defender_id, damage)

	# Emit updated snapshot for the defender
	EventBus.combatant_snapshot_updated.emit(_snapshot(defender_id))
	
	
	# Check for death
	if def.current_hp <= 0:
		def.current_hp = 0
		combatants[defender_id]["is_alive"] = false
		EventBus.combatant_defeated.emit(defender_id)

	# Check if the battle is over (victory/defeat)
	_check_end_battle()
	
func _action_attack(attacker_id: String, defender_id: String):
	var atk = combatants[attacker_id]["stats"]
	var def = combatants[defender_id]["stats"]
	var damage = max(1, atk.attack - def.defense / 2)

	_apply_damage(attacker_id, defender_id, damage)	

func _action_defend(user_id: String):
	combatants[user_id]["defending"] = true
	EventBus.combatant_snapshot_updated.emit(_snapshot(user_id))

func _action_item(user_id: String, item_id: String):
	# The "target" for healing is the active hero (we're using the same user_id for now)
	var item_data = GameState.use_item(item_id)
	if not item_data:
		return

	match item_data.effect_type:
		"heal_hp":
			var stats = combatants[user_id]["stats"]
			var heal_amount = item_data.effect_value
			stats.current_hp = min(stats.current_hp + heal_amount, stats.max_hp)
			EventBus.combatant_snapshot_updated.emit(_snapshot(user_id))
			EventBus.battle_message.emit(user_id.capitalize() + " used " + item_data.item_name + "!")
			
					
func _check_end_battle():
	var players_alive = false
	var enemies_alive = false
	for id in combatants:
		if combatants[id]["is_alive"]:
			if combatants[id]["is_player"]:
				players_alive = true
			else:
				enemies_alive = true

	if not players_alive:
		battle_active = false
		EventBus.battle_defeat.emit()
	elif not enemies_alive:
		battle_active = false
		var total_gold = _calculate_gold()
		var exp_per_hero = _calculate_and_distribute_exp()
		EventBus.battle_victory.emit(exp_per_hero, total_gold)

func _on_battle_ended(result: String):
	battle_active = false
	combatants.clear()
	atb_timers.clear()
	turn_queue.clear()
	active_combatant_id = ""
	enemies.clear()


# ------------------------------------------------------------
# Helpers
# ------------------------------------------------------------
func _get_alive_snapshots(dict_ids: Array) -> Dictionary:
	var snap = {}
	for id in dict_ids:
		if combatants[id]["is_alive"]:
			snap[id] = _snapshot(id)
	return snap

func _emit_battle_initialized():
	var party_ids = []
	for id in combatants:
		if combatants[id]["is_player"]:
			party_ids.append(id)
	EventBus.battle_initialized.emit(
		_snapshot_dict(party_ids),
		_snapshot_dict(enemies)   # enemies list already contains only alive? Actually enemies are alive at start.
	)

func _intro_message(enemy_names: Array) -> String:
	var count = enemy_names.size()
	var names = []
	for e in enemy_names:
		names.append(_snapshot(e)["name"])
	if count == 1:
		return "A " + names[0] + " appears!"
	elif count == 2:
		return names[0] + " and " + names[1] + " appear!"
	else:
		return "Wild " + ", ".join(names.slice(0, -1)) + " and " + names[-1] + " appear!"

func _calculate_exp() -> int:
	var total = 0
	for eid in enemies:
		total += combatants[eid]["stats"].exp_yield
	return total

func _calculate_gold() -> int:
	var total = 0
	for eid in enemies:
		total += combatants[eid]["stats"].gold_yield
	return total

func _calculate_and_distribute_exp() -> Dictionary:
	var total_exp = _calculate_exp()
	var alive_heroes = []
	for id in combatants:
		if combatants[id]["is_player"] and combatants[id]["is_alive"]:
			alive_heroes.append(id)
	if alive_heroes.size() == 0:
		return {}
	var exp_each = total_exp / alive_heroes.size()
	var result = {}
	for hero_id in alive_heroes:
		var leveled = GameState.add_exp(hero_id, exp_each)
		result[hero_id] = {
			"earned": exp_each,
			"leveled_up": leveled,
			"new_level": GameState.hero_level[hero_id]
		}
	return result
