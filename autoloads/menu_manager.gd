extends Node

var party_menu_scene = preload("res://scenes/ui/party_menu.tscn")

func _input(event):
	if event.is_action_pressed("menu"):
		_open_menu()

func _open_menu():
	# Don't open menu during battles
	if SceneDirector.current_screen is BattleScene: return
	if SceneDirector.is_transitioning: return

	var menu = party_menu_scene.instantiate()
	menu.name = "PartyMenu"
	get_tree().root.add_child(menu)
	get_tree().paused = true

func _close_menu():
	var menu = get_node_or_null("/root/PartyMenu")
	if menu:
		menu.queue_free()
	get_tree().paused = false