extends Node

# Party data, inventory, flags will go here
var player_position: Vector3 = Vector3.ZERO

var party_members: Array[String] = ["sam", "alex", "maya"]

# Stats for each hero (loaded from .tres files)
var hero_stats: Dictionary = {}   # id -> CombatantStats

# Per‑hero progression
var hero_exp: Dictionary = {}          # hero_id -> int
var hero_level: Dictionary = {}        # hero_id -> int
var hero_next_level: Dictionary = {}   # hero_id -> int


func _ready():
	# Load all hero stats at game start
	hero_stats["sam"] = load("res://resources/battle/sam_stats.tres") as CombatantStats
	hero_stats["alex"] = load("res://resources/battle/alex_stats.tres") as CombatantStats
	hero_stats["maya"] = load("res://resources/battle/maya_stats.tres") as CombatantStats

	# Init progression for each hero
	for hero_id in party_members:
		hero_exp[hero_id] = 0
		hero_level[hero_id] = hero_stats[hero_id].level
		hero_next_level[hero_id] = hero_stats[hero_id].exp_to_next
		
		
func get_alive_heroes() -> Array:
	var alive = []
	for id in party_members:
		if hero_stats.has(id) and hero_stats[id].current_hp > 0:
			alive.append(id)
	return alive
	
	
func save_position(pos: Vector3):
	player_position = pos
	

# Add EXP to a specific hero – returns true if they leveled up
func add_exp(hero_id: String, amount: int) -> bool:
	if not hero_exp.has(hero_id):
		return false
	hero_exp[hero_id] += amount
	var leveled = false
	while hero_exp[hero_id] >= hero_next_level[hero_id]:
		hero_exp[hero_id] -= hero_next_level[hero_id]
		hero_level[hero_id] += 1
		hero_next_level[hero_id] = int(hero_next_level[hero_id] * 1.5)
		leveled = true
	return leveled

func get_all_hero_ids() -> Array:
	return party_members  # or filter by alive if needed
	
