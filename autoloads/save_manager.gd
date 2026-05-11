extends Node

const SAVE_PATH = "user://save_game.tres"

func _ready():
    EventBus.save_requested.connect(_on_save_requested)


## Returns true if a save file exists
func has_save() -> bool:
    return FileAccess.file_exists(SAVE_PATH)

## Save the current game state
func save_game() -> void:
    var save_data = SaveData.new()

    # Collect everything from GameState
    save_data.party_members    = GameState.party_members.duplicate()
    save_data.hero_levels      = GameState.hero_level.duplicate()
    save_data.hero_exp         = GameState.hero_exp.duplicate()
    save_data.hero_next_level  = GameState.hero_next_level.duplicate()
    save_data.hero_stats       = GameState.hero_stats.duplicate()   # each value is CombatantStats
    save_data.inventory        = GameState.inventory.duplicate()

    save_data.current_level_path = GameState.current_level_path
    save_data.player_position    = GameState.player_position
    save_data.spawn_point        = GameState.spawn_point
    save_data.interactions_used  = GameState.interactions_used.duplicate()
    save_data.quest_flags        = GameState.quest_flags.duplicate()

    var error = ResourceSaver.save(save_data, SAVE_PATH)
    if error != OK:
        push_error("Failed to save game!")

## Load the saved game state and apply it to GameState
func load_game() -> void:
    if not has_save():
        return

    var save_data = ResourceLoader.load(SAVE_PATH) as SaveData
    if not save_data:
        push_error("Failed to load save file!")
        return

    # Restore GameState
    GameState.party_members = save_data.party_members
    GameState.hero_level    = save_data.hero_levels
    GameState.hero_exp      = save_data.hero_exp
    GameState.hero_next_level = save_data.hero_next_level
    GameState.hero_stats    = save_data.hero_stats
    GameState.inventory     = save_data.inventory

    GameState.current_level_path = save_data.current_level_path
    GameState.player_position    = save_data.player_position
    GameState.spawn_point        = save_data.spawn_point
    GameState.interactions_used  = save_data.interactions_used
    GameState.quest_flags        = save_data.quest_flags

## Delete the save file (optional)
func delete_save() -> void:
    DirAccess.remove_absolute(SAVE_PATH)


#helper for Interactable nodes to trigger a save when using a save point
func _on_save_requested():
    save_game()