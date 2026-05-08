extends Node

# Original core signals
signal dialogue_triggered(dialogue_id: String)
signal battle_started(encounter_data: Dictionary)
signal battle_ended(result: String)

# New battle flow signals

signal action_selected(combatant_id: String, action: String, target_id: String)
signal damage_dealt(target_id: String, amount: int)
signal combatant_defeated(combatant_id: String)
signal battle_message(text: String)

signal player_turn_ready(enemy_ids: Array)
signal combatant_hp_updated(combatant_id: String, current_hp: int, max_hp: int)
