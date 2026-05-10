extends Node

var combatants: Dictionary = {}         # id -> { stats, is_player, is_alive, mp, stamina, ammo }
var atb_timers: Dictionary = {}         # id -> float 0..1
var turn_queue: Array = []              # ids ready to act
var active_combatant_id: String = ""
var battle_active: bool = false
var enemies: Array = []                 # ordered enemy ids

@export var atb_base_speed: float = 0.5

func _ready():
	EventBus.battle_started.connect(_on_battle_started)
	EventBus.action_selected.connect(_on_action_selected)
	EventBus.battle_ended.connect(_on_battle_ended)
	EventBus.action_animation_complete.connect(_on_action_animation_complete)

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
		"model": st.model,
		
		# Resource values (all four fields, but only the relevant ones will be shown)
		"current_mp": c.get("mp", 0),
		"max_mp": st.max_mp,
		"current_stamina": c.get("stamina", 0),
		"max_stamina": st.max_stamina,
		"current_ammo": c.get("ammo", 0),
		"max_ammo": st.max_ammo
		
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
			"is_alive": true,
			"mp": stats.current_mp,
			"stamina": stats.max_stamina,
			"ammo": stats.max_ammo
		}
		atb_timers[hero_id] = 0.0

	# Enemies – generate unique IDs for duplicates
	var enemy_counts = {}   # base_name -> number of instances so far
	for enemy_name in encounter_data["enemies"]:
		# Build a unique key (e.g., "slime", "slime_2", "slime_3")
		var key = enemy_name
		if enemy_counts.has(enemy_name):
			enemy_counts[enemy_name] += 1
			key = enemy_name + "_" + str(enemy_counts[enemy_name])
		else:
			enemy_counts[enemy_name] = 1

		var stats_path = "res://resources/characters/" + enemy_name + "_stats.tres"
		var enemy_stats: CombatantStats = load(stats_path).duplicate(true)
		combatants[key] = {
			"stats": enemy_stats,
			"is_player": false,
			"is_alive": true,
			"mp": enemy_stats.current_mp,
			"stamina": enemy_stats.max_stamina,
			"ammo": enemy_stats.max_ammo
		}
		atb_timers[key] = 0.0
		enemies.append(key)

	await SceneDirector.load_battle(encounter_data)
	_emit_battle_initialized()
	EventBus.battle_event.emit(_intro_message(encounter_data["enemies"]), { "type": "notification" })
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
		if id == active_combatant_id:
			continue

		var speed_stat = combatants[id]["stats"].speed
		var new_progress = atb_timers[id] + atb_base_speed * (speed_stat / 20.0) * delta
		atb_timers[id] = new_progress

		if combatants[id]["is_player"]:
			EventBus.atb_progress_updated.emit(id, new_progress)

		if new_progress >= 1.0 and id not in turn_queue:
			turn_queue.append(id)

	while turn_queue.size() > 0 and active_combatant_id == "":
		var next_id = turn_queue.pop_front()
		if not combatants[next_id]["is_alive"]:
			continue
		_start_turn(next_id)

# ------------------------------------------------------------
# Turn handling
# ------------------------------------------------------------
func _on_action_animation_complete():
	# Only end the turn if the battle is still active and we have an acting combatant
	if not battle_active or active_combatant_id == "":
		return
	_end_current_turn()
	
func _start_turn(combatant_id: String):
	combatants[combatant_id].erase("defending")
	active_combatant_id = combatant_id
	atb_timers[combatant_id] = 0.0
	if combatants[combatant_id]["is_player"]:
		EventBus.atb_progress_updated.emit(combatant_id, 0.0)
		_player_turn(combatant_id)
	else:
		await get_tree().create_timer(1.0).timeout
		if battle_active and combatants[combatant_id]["is_alive"]:
			_enemy_turn(combatant_id)

func _player_turn(hero_id: String):
	EventBus.battle_event.emit(_snapshot(hero_id)["name"] + "'s turn!", { "type": "turn" })
	EventBus.player_turn_ready.emit(
		_snapshot(hero_id),
		_get_alive_snapshots(enemies),
		_get_skills_with_affordability(hero_id)
	)

func _enemy_turn(enemy_id: String):
	var alive_heroes = []
	for id in combatants:
		if combatants[id]["is_player"] and combatants[id]["is_alive"]:
			alive_heroes.append(id)
	if alive_heroes.size() == 0:
		return

	# Decide whether to use a skill (30% chance if any affordable skill)
	var skills_info = _get_skills_with_affordability(enemy_id)
	var affordable_skills: Array[SkillData] = []
	for info in skills_info:
		if info["affordable"]:
			affordable_skills.append(info["skill"])

	var should_use_skill = affordable_skills.size() > 0 and randf() < 0.3

	var action_data = {}

	if should_use_skill:
		var skill = affordable_skills[randi() % affordable_skills.size()]
		# Determine target(s) based on skill target_type
		var targets = []
		match skill.target_type:
			"self":
				targets = [enemy_id]
			"single_enemy", "single_ally":
				# For simplicity, enemy always targets a random hero
				targets = [alive_heroes[randi() % alive_heroes.size()]]
			"all_enemies":   # enemy targeting "all enemies" would hit all heroes
				targets = alive_heroes.duplicate()
			"all_allies":
				# All allies (other enemies) – for a heal/support skill
				for id in enemies:
					if id != enemy_id and combatants[id]["is_alive"]:
						targets.append(id)
			_:
				targets = [alive_heroes[randi() % alive_heroes.size()]]

		action_data = {
			"type": "skill",
			"skill_id": skill.skill_id,
			"target_ids": targets
		}
		_emit_battle_event(enemy_id, "skill", targets, skill.skill_name)
	else:
		var target = alive_heroes[randi() % alive_heroes.size()]
		action_data = {
			"type": "attack",
			"target_ids": [target]
		}
		_emit_battle_event(enemy_id, "attack", [target])

	_execute_action(enemy_id, action_data)
	

func _on_action_selected(combatant_id: String, action_data: Dictionary):
	if combatant_id != active_combatant_id:
		return

	var type = action_data["type"]
	var target_ids = action_data.get("target_ids", [])

	# Emit battle event (with meta) before executing effect
	match type:
		"attack":
			_emit_battle_event(combatant_id, "attack", action_data["target_ids"])
		"defend":
			_emit_battle_event(combatant_id, "defend", [])
		"item":
			_emit_battle_event(combatant_id, "item", action_data["target_ids"], action_data.get("item_name", ""))
		"skill":
			_emit_battle_event(combatant_id, "skill", action_data["target_ids"], action_data.get("skill_name", ""))
			
	_execute_action(combatant_id, action_data)
	

func _execute_action(user_id: String, action: Dictionary):
	match action["type"]:
		"attack":
			_action_attack(user_id, action["target_ids"][0])   # attack still single target (first)
		"defend":
			_action_defend(user_id)
		"item":
			_action_item(user_id, action["item_id"], action["target_ids"])
		"skill":
			_action_skill(user_id, action["skill_id"], action["target_ids"])
		_:
			push_warning("Unknown action: " + action["type"])

func _end_current_turn():
	await get_tree().create_timer(1.0).timeout
	if active_combatant_id != "":
		active_combatant_id = ""

# ------------------------------------------------------------
# Action event (helper)
# ------------------------------------------------------------
func _emit_battle_event(user_id: String, action_type: String, target_ids: Array, action_label: String = ""):
	var meta = {
		"type": "action",
		"attacker_id": user_id,
		"action_type": action_type,
		"target_ids": target_ids,
		"label": action_label          # generic label (skill name, item name, etc.)
	}

	var attacker_name = _snapshot(user_id)["name"]
	var target_names = []
	for tid in target_ids:
		target_names.append(_snapshot(tid)["name"])
	var target_text = ", ".join(target_names)

	var text = ""
	match action_type:
		"attack":
			text = attacker_name + " attacks " + target_text + "!"
		"defend":
			text = attacker_name + " defends!"
		"skill":
			var label = action_label if action_label != "" else "a skill"
			text = attacker_name + " uses " + label + " on " + target_text + "!"
		"item":
			var label = action_label if action_label != "" else "an item"
			text = attacker_name + " uses " + label + " on " + target_text + "!"

	EventBus.battle_event.emit(text, meta)
	

# ------------------------------------------------------------
# Actions
# ------------------------------------------------------------
func _action_attack(attacker_id: String, defender_id: String):
	var atk = combatants[attacker_id]["stats"]
	var def = combatants[defender_id]["stats"]
	var damage = max(1, atk.attack - def.defense / 2)
	_apply_damage(attacker_id, defender_id, damage)

func _action_defend(user_id: String):
	combatants[user_id]["defending"] = true
	EventBus.combatant_snapshot_updated.emit(_snapshot(user_id))

func _action_item(user_id: String, item_id: String, target_ids: Array):
	var item_data = GameState.use_item(item_id)
	if not item_data:
		return

	for target_id in target_ids:
		for effect in item_data.effects:
			_apply_effect(user_id, target_id, effect)   # user_id is the item user (stat_scale false for most items)

	# Notification
	EventBus.battle_event.emit(
		_snapshot(user_id)["name"] + " used " + item_data.item_name + "!",
		{ "type": "notification" }
	)
	

func _action_skill(user_id: String, skill_id: String, target_ids: Array):
	var skill: SkillData = null
	for s in combatants[user_id]["stats"].skills:
		if s.skill_id == skill_id:
			skill = s
			break
	if not skill:
		return

	# Deduct resource (once)
	match skill.resource_type:
		"mp":      combatants[user_id]["mp"] -= skill.resource_cost
		"stamina": combatants[user_id]["stamina"] -= skill.resource_cost
		"ammo":    combatants[user_id]["ammo"] -= skill.resource_cost
	combatants[user_id]["stats"].current_mp = combatants[user_id]["mp"]

	# Apply each effect to every target
	for target_id in target_ids:
		for effect in skill.effects:
			_apply_effect(user_id, target_id, effect)

	EventBus.combatant_snapshot_updated.emit(_snapshot(user_id))
	
	
func _apply_damage(attacker_id: String, defender_id: String, damage: int):
	
	if combatants[defender_id].get("defending", false):
		damage = max(1, damage / 2)
	var def = combatants[defender_id]["stats"]
	def.current_hp -= damage

	EventBus.damage_dealt.emit(attacker_id, defender_id, damage)
	EventBus.combatant_snapshot_updated.emit(_snapshot(defender_id))

	if def.current_hp <= 0:
		def.current_hp = 0
		combatants[defender_id]["is_alive"] = false
		EventBus.combatant_defeated.emit(defender_id)

	_check_end_battle()

# ------------------------------------------------------------
# Helpers
# ------------------------------------------------------------
func _apply_effect(user_id: String, target_id: String, effect: EffectData):
	var target = combatants[target_id]["stats"]
	var value = effect.value

	# Scale value based on user stats if flagged
	if effect.stat_scale:
		var user = combatants[user_id]["stats"]
		match effect.effect_type:
			"damage":
				value += (user.magic_attack if user.magic_attack else user.attack)
			"heal_hp":
				value += int((user.magic_attack if user.magic_attack else user.attack) * 0.5)
			# future scaling types here

	# Apply the effect
	match effect.effect_type:
		"damage":
			var dmg = max(1, value - target.magic_defense / 2)
			_apply_damage(user_id, target_id, dmg)
		"heal_hp":
			target.current_hp = min(target.current_hp + value, target.max_hp)
			EventBus.combatant_snapshot_updated.emit(_snapshot(target_id))
		"heal_mp":
			combatants[target_id]["mp"] = min(combatants[target_id]["mp"] + value, target.max_mp)
			target.current_mp = combatants[target_id]["mp"]
			EventBus.combatant_snapshot_updated.emit(_snapshot(target_id))
		"heal_stamina":
			combatants[target_id]["stamina"] = min(combatants[target_id]["stamina"] + value, target.max_stamina)
			EventBus.combatant_snapshot_updated.emit(_snapshot(target_id))
		"heal_ammo":
			combatants[target_id]["ammo"] = min(combatants[target_id]["ammo"] + value, target.max_ammo)
			EventBus.combatant_snapshot_updated.emit(_snapshot(target_id))
		# Additional effects (cure_poison, buff, debuff) will be added here later
		
				
func _get_skills_with_affordability(combatant_id: String) -> Array:
	var c = combatants[combatant_id]
	var stats: CombatantStats = c["stats"]
	var skills_info = []
	for skill in stats.skills:
		if skill.required_level > stats.level:
			continue
		var affordable = true
		match skill.resource_type:
			"mp":      affordable = c["mp"] >= skill.resource_cost
			"stamina": affordable = c["stamina"] >= skill.resource_cost
			"ammo":    affordable = c["ammo"] >= skill.resource_cost
		skills_info.append({ "skill": skill, "affordable": affordable })
	return skills_info

func _get_alive_snapshots(dict_ids: Array) -> Dictionary:
	var snap = {}
	for id in dict_ids:
		if combatants[id]["is_alive"]:
			snap[id] = _snapshot(id)
	return snap

func _check_end_battle():
	var p_alive = false
	var e_alive = false
	for id in combatants:
		if combatants[id]["is_alive"]:
			if combatants[id]["is_player"]: p_alive = true
			else: e_alive = true
	if not p_alive:
		battle_active = false
		EventBus.battle_defeat.emit()
	elif not e_alive:
		battle_active = false
		var gold = _calculate_gold()
		var exp_per_hero = _calculate_and_distribute_exp()
		EventBus.battle_victory.emit(exp_per_hero, gold)

func _calculate_exp() -> int:
	var total = 0
	for eid in enemies: total += combatants[eid]["stats"].exp_yield
	return total

func _calculate_gold() -> int:
	var total = 0
	for eid in enemies: total += combatants[eid]["stats"].gold_yield
	return total

func _calculate_and_distribute_exp() -> Dictionary:
	var total_exp = _calculate_exp()
	var alive_heroes = []
	for id in combatants:
		if combatants[id]["is_player"] and combatants[id]["is_alive"]:
			alive_heroes.append(id)
	if alive_heroes.size() == 0: return {}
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

func _emit_battle_initialized():
	var party_ids = []
	for id in combatants:
		if combatants[id]["is_player"]: party_ids.append(id)
	EventBus.battle_initialized.emit(_snapshot_dict(party_ids), _snapshot_dict(enemies))

func _intro_message(names: Array) -> String:
	var count = names.size()
	var display_names = []
	for n in names: display_names.append(_snapshot(n)["name"])
	if count == 1: return "A " + display_names[0] + " appears!"
	elif count == 2: return display_names[0] + " and " + display_names[1] + " appear!"
	else: return "Wild " + ", ".join(display_names.slice(0, -1)) + " and " + display_names[-1] + " appear!"

func _on_battle_ended(result: String):
	battle_active = false
	combatants.clear()
	atb_timers.clear()
	turn_queue.clear()
	active_combatant_id = ""
	enemies.clear()
