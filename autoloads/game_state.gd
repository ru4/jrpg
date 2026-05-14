extends Node

# Party data, inventory, flags will go here
var player_position: Vector3 = Vector3.ZERO

var party_members: Array[String] = ["sam", "alex", "maya"]

var interactions_used: Dictionary = {}   # id -> bool


# Stats for each hero (loaded from .tres files)
var hero_stats: Dictionary = {}   # id -> CombatantStats

# Per‑hero progression
var hero_exp: Dictionary = {}          # hero_id -> int
var hero_level: Dictionary = {}        # hero_id -> int
var hero_next_level: Dictionary = {}   # hero_id -> int

var hero_stamina: Dictionary = {}   # hero_id -> int (Sam)
var hero_ammo: Dictionary = {}      # hero_id -> int (Alex)

#Save data
var current_level_path: String = ""
var quest_flags: Dictionary = {}

var last_spawn_name: String = "PlayerSpawn"

# item_id -> count
var inventory: Dictionary = {
	"potion": 3,
	"elixir": 5
	
}
# Equipment inventory (item_id -> count)
var equipment_inventory: Dictionary = {
	"basic_gun": 2,
	"leather_jacket": 1
}

# item_id -> ItemData (loaded at startup)
var item_database: Dictionary = {}

# Equipped slots per hero
var hero_equipment: Dictionary = {}   # hero_id -> { "weapon": EquipmentData, "armor": EquipmentData }


func _ready():
	# Load all hero stats at game start
	# Load hero stats (duplicate so original .tres files stay pristine)
	var base_sam = load("res://resources/characters/sam_stats.tres") as CombatantStats
	var base_alex = load("res://resources/characters/alex_stats.tres") as CombatantStats
	var base_maya = load("res://resources/characters/maya_stats.tres") as CombatantStats
	hero_stats["sam"] = base_sam.duplicate(true)
	hero_stats["alex"] = base_alex.duplicate(true)
	hero_stats["maya"] = base_maya.duplicate(true)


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
		
	# Initialize empty equipment slots for every party member
	for hero_id in party_members:
		if not hero_equipment.has(hero_id):
			hero_equipment[hero_id] = { "weapon": null, "armor": null }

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
	stats.level += 1 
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
		return { "leveled_up": false, "new_level": 0, "stat_changes": {}, "new_skills": [] }

	var old_level = hero_level[hero_id]          # remember old level
	hero_exp[hero_id] += amount
	var leveled = false
	var total_changes = {}

	while hero_exp[hero_id] >= hero_next_level[hero_id]:
		hero_exp[hero_id] -= hero_next_level[hero_id]
		hero_level[hero_id] += 1
		hero_next_level[hero_id] = int(hero_next_level[hero_id] * 1.5)
		var changes = _apply_level_up(hero_id)
		for key in changes:
			if key in total_changes: total_changes[key] += changes[key]
			else: total_changes[key] = changes[key]
		leveled = true

	var new_level = hero_level[hero_id]
	var new_skills = []
	if leveled and new_level > old_level:
		# Find all skills with required_level between old_level+1 and new_level
		var stats = hero_stats[hero_id]
		for skill in stats.skills:
			if skill.required_level > old_level and skill.required_level <= new_level:
				new_skills.append({
					"skill_id": skill.skill_id,
					"skill_name": skill.skill_name
				})

	return {
		"leveled_up": leveled,
		"new_level": new_level,
		"stat_changes": total_changes,
		"new_skills": new_skills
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




func get_effective_stats(hero_id: String) -> CombatantStats:
	var base = hero_stats[hero_id]
	var stats = base.duplicate(true)
	var eq = hero_equipment.get(hero_id, {})
	for slot_name in eq:
		var item: EquipmentData = eq[slot_name]
		if item:
			stats.attack += item.attack_bonus
			stats.defense += item.defense_bonus
			stats.speed += item.speed_bonus
			stats.magic_attack += item.magic_attack_bonus
			stats.magic_defense += item.magic_defense_bonus
	return stats


func equip(hero_id: String, equipment_id: String) -> bool:
	if not equipment_inventory.has(equipment_id) or equipment_inventory[equipment_id] <= 0:
		return false
	# Load the equipment resource (assuming it's in res://resources/items/equipment/)
	var item = load("res://resources/items/equipment/" + equipment_id + ".tres") as EquipmentData
	if not item:
		return false
	var slot_key = item.slot   # "weapon" or "armor"
	var old = hero_equipment[hero_id][slot_key]
	# Unequip old item (put it back to inventory)
	if old:
		equipment_inventory[old.equipment_id] = equipment_inventory.get(old.equipment_id, 0) + 1
	# Equip new
	hero_equipment[hero_id][slot_key] = item
	equipment_inventory[equipment_id] -= 1
	if equipment_inventory[equipment_id] <= 0:
		equipment_inventory.erase(equipment_id)
	return true

func unequip(hero_id: String, slot_name: String) -> bool:
	var item: EquipmentData = hero_equipment[hero_id][slot_name]
	if not item:
		return false
	hero_equipment[hero_id][slot_name] = null
	equipment_inventory[item.equipment_id] = equipment_inventory.get(item.equipment_id, 0) + 1
	return true
	

func reset_to_defaults() -> void:
	# Reset party
	party_members = ["sam", "alex", "maya"]
	hero_level.clear()
	hero_exp.clear()
	hero_next_level.clear()
	hero_stats.clear()
	inventory = { "potion": 3 }

	# Reload base stats (duplicated)
	hero_stats["sam"] = load("res://resources/characters/sam_stats.tres").duplicate(true)
	hero_stats["alex"] = load("res://resources/characters/alex_stats.tres").duplicate(true)
	hero_stats["maya"] = load("res://resources/characters/maya_stats.tres").duplicate(true)

	hero_level["sam"] = 1
	hero_exp["sam"] = 0
	hero_next_level["sam"] = hero_stats["sam"].exp_to_next
	hero_level["alex"] = 1
	hero_exp["alex"] = 0
	hero_next_level["alex"] = hero_stats["alex"].exp_to_next
	hero_level["maya"] = 1
	hero_exp["maya"] = 0
	hero_next_level["maya"] = hero_stats["maya"].exp_to_next

	# World state
	current_level_path = ""
	player_position = Vector3.ZERO
	interactions_used.clear()
	quest_flags.clear()


func is_interaction_used(interaction_id: String) -> bool:
	return interactions_used.get(interaction_id, false)

func set_interaction_used(interaction_id: String, state: bool) -> void:
	interactions_used[interaction_id] = state