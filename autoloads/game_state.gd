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

var hero_stamina: Dictionary = {}   # hero_id -> int (Sam)
var hero_ammo: Dictionary = {}      # hero_id -> int (Alex)



# item_id -> count
var inventory: Dictionary = {
	"potion": 3,
	
}

# item_id -> ItemData (loaded at startup)
var item_database: Dictionary = {}


func _ready():
	# Load all hero stats at game start
	hero_stats["sam"] = load("res://resources/characters/sam_stats.tres") as CombatantStats
	hero_stats["alex"] = load("res://resources/characters/alex_stats.tres") as CombatantStats
	hero_stats["maya"] = load("res://resources/characters/maya_stats.tres") as CombatantStats

	# Init progression for each hero
	for hero_id in party_members:
		hero_exp[hero_id] = 0
		hero_level[hero_id] = hero_stats[hero_id].level
		hero_next_level[hero_id] = hero_stats[hero_id].exp_to_next
		

	# Load item database
	var dir = DirAccess.open("res://resources/items/")
	if dir:
		dir.list_dir_begin()
		var file_name = dir.get_next()
		while file_name != "":
			if file_name.ends_with(".tres"):
				var item = load("res://resources/items/" + file_name) as ItemData
				if item and item.item_id != "":
					item_database[item.item_id] = item
			file_name = dir.get_next()
		dir.list_dir_end()
		
			
func get_alive_heroes() -> Array:
	var alive = []
	for id in party_members:
		if hero_stats.has(id) and hero_stats[id].current_hp > 0:
			alive.append(id)
	return alive
	
	
func save_position(pos: Vector3):
	player_position = pos
	

func _apply_level_up(hero_id: String) -> Dictionary:
	var stats = hero_stats[hero_id]
	var changes = {}
	changes["max_hp"] = stats.growth_hp
	stats.max_hp += stats.growth_hp
	stats.current_hp = stats.max_hp
	changes["max_mp"] = stats.growth_mp
	stats.max_mp += stats.growth_mp
	stats.current_mp = stats.max_mp
	changes["attack"] = stats.growth_attack
	stats.attack += stats.growth_attack
	changes["defense"] = stats.growth_defense
	stats.defense += stats.growth_defense
	changes["speed"] = stats.growth_speed
	stats.speed += stats.growth_speed
	changes["magic_attack"] = stats.growth_magic_attack
	stats.magic_attack += stats.growth_magic_attack
	changes["magic_defense"] = stats.growth_magic_defense
	stats.magic_defense += stats.growth_magic_defense
	# Remove any zero changes to keep output clean
	for key in changes.keys():
		if changes[key] == 0:
			changes.erase(key)
	return changes


# Add EXP to a specific hero – returns true if they leveled up
func add_exp(hero_id: String, amount: int) -> Dictionary:
	if not hero_exp.has(hero_id):
		return { "leveled_up": false, "new_level": 0, "stat_changes": {} }
	hero_exp[hero_id] += amount
	var leveled = false
	var total_changes = {}
	while hero_exp[hero_id] >= hero_next_level[hero_id]:
		hero_exp[hero_id] -= hero_next_level[hero_id]
		hero_level[hero_id] += 1
		hero_next_level[hero_id] = int(hero_next_level[hero_id] * 1.5)
		var changes = _apply_level_up(hero_id)
		# Merge changes (if multiple levels happen at once, sum them)
		for key in changes:
			if key in total_changes:
				total_changes[key] += changes[key]
			else:
				total_changes[key] = changes[key]
		leveled = true
	return {
		"leveled_up": leveled,
		"new_level": hero_level[hero_id],
		"stat_changes": total_changes
	}


	
	
func get_all_hero_ids() -> Array:
	return party_members  # or filter by alive if needed
	

func use_item(item_id: String) -> ItemData:
	if not inventory.has(item_id) or inventory[item_id] <= 0:
		return null
	inventory[item_id] -= 1
	if inventory[item_id] <= 0:
		inventory.erase(item_id)
	return item_database.get(item_id, null)
	


#for world UI (e.g., skill list outside battle).
func get_available_skills(hero_id: String) -> Array[SkillData]:
	var stats = hero_stats[hero_id]
	var skills: Array[SkillData] = []
	for skill in stats.skills:
		if skill.required_level > hero_level[hero_id]:
			continue
		# Check resource
		match skill.resource_type:
			"mp":
				if stats.current_mp < skill.resource_cost:
					continue
			"stamina":
				if hero_stamina.get(hero_id, 0) < skill.resource_cost:
					continue
			"ammo":
				if hero_ammo.get(hero_id, 0) < skill.resource_cost:
					continue
		skills.append(skill)
	return skills
