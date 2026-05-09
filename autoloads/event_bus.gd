extends Node

# dialoge trigger
signal dialogue_triggered(dialogue_id: String)

# dialoge start/end
signal dialogue_started()
signal dialogue_ended()

signal battle_started(encounter_data: Dictionary)
signal battle_ended(result: String)

# Battle flow signals (all combatant data uses snapshot dictionaries)
signal battle_initialized(party: Dictionary, enemies: Dictionary)
# party/enemies: Dictionary of id -> snapshot

signal player_turn_ready(hero_snapshot: Dictionary, enemies: Dictionary)
# hero_snapshot: single snapshot, enemies: Dictionary of snapshots

signal action_selected(combatant_id: String, action: String, target_id: String)
signal damage_dealt(attacker_id: String, target_id: String, amount: int)

signal combatant_snapshot_updated(snapshot: Dictionary)
signal combatant_defeated(combatant_id: String)

signal battle_victory(exp_per_hero: Dictionary, total_gold: int)
# exp_per_hero: hero_id -> { "earned": int, "leveled_up": bool, "new_level": int }

signal battle_defeat()

signal battle_message(text: String)

signal atb_progress_updated(combatant_id: String, progress: float)
# progress is 0.0 to 1.0
