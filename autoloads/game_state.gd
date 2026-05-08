extends Node

# Party data, inventory, flags will go here
var player_position: Vector3 = Vector3.ZERO

func save_position(pos: Vector3):
	player_position = pos
