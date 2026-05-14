extends Node

# Exploration & dialogue
signal dialogue_triggered(dialogue_id: String)
signal dialogue_started()
signal dialogue_ended()

# Battle flow
signal battle_started(encounter_data: Dictionary)
signal battle_ended(result: String)

signal battle_initialized(party: Dictionary, enemies: Dictionary)
# party/enemies: Dictionary of id -> CombatantSnapshot

signal player_turn_ready(hero_snapshot: Dictionary, enemies: Dictionary, skills: Array)
# skills: Array of { "skill": SkillData, "affordable": bool }

signal action_selected(combatant_id: String, action_data: Dictionary)
# action_data: { "type": "attack"/"defend"/"item"/"skill", "target_id": ..., "skill_id": ..., "item_id": ... }

signal damage_dealt(target_id: String, amount: int)

signal combatant_snapshot_updated(snapshot: Dictionary)
signal combatant_defeated(combatant_id: String)

signal battle_victory(exp_per_hero: Dictionary, total_gold: int)
signal battle_defeat()

# Unified event –  UI state, animation triggers
signal battle_event(meta: Dictionary)
# meta.type: "turn", "action", "notification", etc.

# Animation sequencing
signal action_sequence_complete()

# ATB visual
signal atb_progress_updated(combatant_id: String, progress: float)

# pause ATB (e.g., for navigating menues)
signal atb_pause(paused: bool)


# save signal for manual saves and auto-saves 
signal save_requested()

signal attack_hit()


signal transition_started()
signal transition_ended()