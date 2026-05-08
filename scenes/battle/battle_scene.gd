extends Control

func _ready():
	# Listen for end battle button
	$Button.pressed.connect(_on_end_battle)

func _on_end_battle():
	EventBus.battle_ended.emit("victory")
