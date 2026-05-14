class_name PartyMenu
extends CanvasLayer

# Currently selected hero
var selected_hero: String = ""

# Node references
@onready var hero_buttons: HBoxContainer = $MarginContainer/VBoxContainer/HeroButtons
@onready var tab_container: TabContainer = $MarginContainer/VBoxContainer/TabContainer
@onready var close_button: Button = $MarginContainer/VBoxContainer/CloseButton

# Status tab labels (populated dynamically)
@onready var status_content: VBoxContainer = $MarginContainer/VBoxContainer/TabContainer/Status/ScrollContainer/VBoxContainer

# Equipment tab references
@onready var weapon_label: Label = $MarginContainer/VBoxContainer/TabContainer/Equipment/ScrollContainer/VBoxContainer/WeaponLabel
@onready var armor_label: Label = $MarginContainer/VBoxContainer/TabContainer/Equipment/ScrollContainer/VBoxContainer/ArmorLabel
@onready var equip_inventory_grid: GridContainer = $MarginContainer/VBoxContainer/TabContainer/Equipment/ScrollContainer/VBoxContainer/InventoryGrid
@onready var unequip_weapon_btn: Button = $MarginContainer/VBoxContainer/TabContainer/Equipment/ScrollContainer/VBoxContainer/UnequipWeaponBtn
@onready var unequip_armor_btn: Button = $MarginContainer/VBoxContainer/TabContainer/Equipment/ScrollContainer/VBoxContainer/UnequipArmorBtn

# Skills tab
@onready var skills_list: VBoxContainer = $MarginContainer/VBoxContainer/TabContainer/Skills/ScrollContainer/VBoxContainer

# Items tab
@onready var items_list: VBoxContainer = $MarginContainer/VBoxContainer/TabContainer/Items/ScrollContainer/VBoxContainer


func _ready():
	# Populate hero selection buttons
	var group = ButtonGroup.new()
	group.allow_unpress = false 

	for hero_id in GameState.party_members:
		var btn = Button.new()
		btn.text = GameState.hero_stats[hero_id].name
		btn.toggle_mode = true
		btn.button_group = group
		btn.pressed.connect(func(): _select_hero(hero_id))
		hero_buttons.add_child(btn)

		# Select the first hero by default
		if hero_id == GameState.party_members[0]:
			btn.button_pressed = true	
			
	close_button.pressed.connect(_on_close)
	
	# Explicitly populate the UI for the default hero
	_select_hero(GameState.party_members[0])
	
	unequip_weapon_btn.pressed.connect(_on_unequip_weapon)
	unequip_armor_btn.pressed.connect(_on_unequip_armor)

func _input(event):
	if event.is_action_pressed("menu"):
		get_viewport().set_input_as_handled()   # stop propagation
		_on_close()
		
func _select_hero(hero_id: String):
	print("Selected hero: ", hero_id)
	selected_hero = hero_id
	_refresh_status()
	_refresh_equipment()
	_refresh_skills()
	_refresh_items()


# --------------------------------------------------
# Status tab
# --------------------------------------------------
func _refresh_status():
	# Clear previous
	for child in status_content.get_children():
		child.queue_free()
	
	if selected_hero == "":
		print("No hero selected")
		return

	var stats = GameState.get_effective_stats(selected_hero)
	print("Stats name: ", stats.name)
	print("Stats HP: ", stats.current_hp, "/", stats.max_hp)
	
	var level = GameState.hero_level[selected_hero]
	var exp = GameState.hero_exp[selected_hero]
	var next = GameState.hero_next_level[selected_hero]

	var lines = [
		"Name: " + stats.name,
		"Level: " + str(level),
		"EXP: " + str(exp) + " / " + str(next),
		"HP: " + str(stats.current_hp) + " / " + str(stats.max_hp),
		"MP: " + str(stats.current_mp) + " / " + str(stats.max_mp),
		"Attack: " + str(stats.attack),
		"Defense: " + str(stats.defense),
		"Speed: " + str(stats.speed),
		"Magic Attack: " + str(stats.magic_attack),
		"Magic Defense: " + str(stats.magic_defense),
	]

	for line in lines:
		var label = Label.new()
		label.text = line
		status_content.add_child(label)
		print("Added label: ", line)
	
	print("Total labels added: ", status_content.get_child_count())
# --------------------------------------------------
# Equipment tab
# --------------------------------------------------
func _refresh_equipment():
	var eq = GameState.hero_equipment[selected_hero]
	var w = eq["weapon"]
	var a = eq["armor"]
	weapon_label.text = "Weapon: " + (w.equipment_name if w else "None") + (" (ATK +" + str(w.attack_bonus) + ")" if w else "")
	armor_label.text = "Armor: " + (a.equipment_name if a else "None") + (" (DEF +" + str(a.defense_bonus) + ")" if a else "")

	_refresh_equip_inventory()


func _refresh_equip_inventory():
	for child in equip_inventory_grid.get_children():
		child.queue_free()

	for item_id in GameState.equipment_inventory:
		if GameState.equipment_inventory[item_id] <= 0:
			continue
		var item = load("res://resources/items/equipment/" + item_id + ".tres") as EquipmentData
		var btn = Button.new()
		btn.text = item.equipment_name + " x" + str(GameState.equipment_inventory[item_id])
		btn.pressed.connect(func(): _equip(item_id))
		equip_inventory_grid.add_child(btn)


func _equip(equipment_id: String):
	if selected_hero == "":
		return
	GameState.equip(selected_hero, equipment_id)
	_refresh_equipment()
	_refresh_status()   # stats may have changed
	_refresh_items()   # If we want to remove from inventory immediately, also refresh items list


func _on_unequip_weapon():
	if selected_hero == "":
		return
	GameState.unequip(selected_hero, "weapon")
	_refresh_equipment()
	_refresh_status()
	_refresh_items()

func _on_unequip_armor():
	if selected_hero == "":
		return
	GameState.unequip(selected_hero, "armor")
	_refresh_equipment()
	_refresh_status()
	_refresh_items()


# --------------------------------------------------
# Skills tab
# --------------------------------------------------
func _refresh_skills():
	for child in skills_list.get_children():
		child.queue_free()

	var stats = GameState.hero_stats[selected_hero]   # base skills list
	for skill in stats.skills:
		var label = Label.new()
		var unlocked = skill.required_level <= GameState.hero_level[selected_hero]
		var text = skill.skill_name + " (Lv " + str(skill.required_level) + ") - " + skill.resource_type + " " + str(skill.resource_cost)
		if not unlocked:
			text += " [LOCKED]"
			label.modulate = Color.GRAY
		label.text = text
		skills_list.add_child(label)


# --------------------------------------------------
# Items tab
# --------------------------------------------------
func _refresh_items():
	for child in items_list.get_children():
		child.queue_free()

	for item_id in GameState.inventory:
		if GameState.inventory[item_id] <= 0:
			continue
		var item = GameState.item_database[item_id]
		var label = Label.new()
		label.text = item.item_name + " x" + str(GameState.inventory[item_id])
		items_list.add_child(label)

	# Also show equipment inventory here (or keep it only in equipment tab)
	for item_id in GameState.equipment_inventory:
		if GameState.equipment_inventory[item_id] <= 0:
			continue
		var item = load("res://resources/items/equipment/" + item_id + ".tres") as EquipmentData
		var label = Label.new()
		label.text = "[Equip] " + item.equipment_name + " x" + str(GameState.equipment_inventory[item_id])
		items_list.add_child(label)


# --------------------------------------------------
# Close
# --------------------------------------------------
func _on_close():
	MenuManager._close_menu()
