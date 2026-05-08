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
# Init
# ------------------------------------------------------------
func _on_battle_started(encounter_data: Dictionary):
	battle_active = false

	# Reset everything
	combatants.clear()
	atb_timers.clear()
	turn_queue.clear()
	enemies.clear()

	# Hero
	var hero_stats = load("res://resources/battle/hero_stats.tres") as CombatantStats
	combatants["hero"] = { "stats": hero_stats, "is_player": true, "is_alive": true }
	atb_timers["hero"] = 0.0

	# Enemies
	for enemy_name in encounter_data["enemies"]:
		var stats_path = "res://resources/battle/" + enemy_name + "_stats.tres"
		var enemy_stats: CombatantStats = load(stats_path)
		combatants[enemy_name] = { "stats": enemy_stats, "is_player": false, "is_alive": true }
		atb_timers[enemy_name] = 0.0
		enemies.append(enemy_name)

	# Load battle scene (fades in)
	await SceneDirector.load_battle(encounter_data)

	# Send initial stat display
	_emit_battle_initialized()

	# Show intro message and start ATB
	EventBus.battle_message.emit(_intro_message(encounter_data["enemies"]))
	battle_active = true

# ------------------------------------------------------------
# ATB loop
# ------------------------------------------------------------
func _process(delta):
	if not battle_active:
		return

	# Fill gauges
	for id in combatants:
		if not combatants[id]["is_alive"]:
			continue
		var speed_stat = combatants[id]["stats"].speed
		atb_timers[id] += atb_base_speed * (speed_stat / 20.0) * delta
		if atb_timers[id] >= 1.0 and id not in turn_queue:
			turn_queue.append(id)

	# Grant next turn (skip dead)
	while turn_queue.size() > 0 and active_combatant_id == "":
		var next_id = turn_queue.pop_front()
		if not combatants[next_id]["is_alive"]:
			continue
		active_combatant_id = next_id
		atb_timers[next_id] = 0.0

		if combatants[next_id]["is_player"]:
			_player_turn()
		else:
			await get_tree().create_timer(1.0).timeout
			if battle_active and combatants[next_id]["is_alive"]:
				_enemy_turn(next_id)

# ------------------------------------------------------------
# Turn handling
# ------------------------------------------------------------
func _player_turn():
	EventBus.battle_message.emit("Choose action")
	EventBus.player_turn_ready.emit({
		"hero_hp": combatants["hero"]["stats"].current_hp,
		"hero_max_hp": combatants["hero"]["stats"].max_hp,
		"enemies": _get_alive_enemy_data()
	})

func _enemy_turn(enemy_id: String):
	_perform_attack(enemy_id, "hero")

func _on_action_selected(combatant_id: String, action: String, target_id: String):
	if combatant_id != active_combatant_id:
		return
	match action:
		"attack":
			_perform_attack(combatant_id, target_id)

# ------------------------------------------------------------
# Combat resolution
# ------------------------------------------------------------
func _perform_attack(attacker_id: String, defender_id: String):
	var atk = combatants[attacker_id]["stats"]
	var def = combatants[defender_id]["stats"]
	var damage = max(1, atk.attack - def.defense / 2)
	def.current_hp -= damage

	EventBus.damage_dealt.emit(defender_id, damage)
	EventBus.combatant_hp_updated.emit(defender_id, def.current_hp, def.max_hp)

	if def.current_hp <= 0:
		def.current_hp = 0
		combatants[defender_id]["is_alive"] = false
		EventBus.combatant_defeated.emit(defender_id)
		_check_end_battle()

	await get_tree().create_timer(1.0).timeout
	atb_timers[active_combatant_id] = 0.0
	active_combatant_id = ""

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
		EventBus.battle_ended.emit("defeat")
	elif not enemies_alive:
		EventBus.battle_ended.emit("victory")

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
func _get_alive_enemy_data() -> Dictionary:
	var data = {}
	for eid in enemies:
		if combatants[eid]["is_alive"]:
			var st = combatants[eid]["stats"]
			data[eid] = { "current_hp": st.current_hp, "max_hp": st.max_hp }
	return data

func _emit_battle_initialized():
	var hero = combatants["hero"]["stats"]
	EventBus.battle_initialized.emit(
		hero.current_hp, hero.max_hp, _get_alive_enemy_data()
	)

func _intro_message(enemy_names: Array) -> String:
	var count = enemy_names.size()
	if count == 1:
		return "A wild " + enemy_names[0] + " appears!"
	elif count == 2:
		return "Wild " + enemy_names[0] + " and " + enemy_names[1] + " appear!"
	else:
		var msg = "Wild "
		for i in range(count):
			if i == count - 1:
				msg += "and " + enemy_names[i]
			else:
				msg += enemy_names[i] + ", "
		return msg + " appear!"
