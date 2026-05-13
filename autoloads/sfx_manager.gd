extends Node

@export var library: SoundLibrary = null

var players: Array[AudioStreamPlayer] = []

func _ready() -> void:
	if not library:
		library = load("res://resources/sfx/default_sfx.tres") as SoundLibrary

	for i in range(4):
		var p = AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		players.append(p)

	# EventBus.damage_dealt.connect(_on_damage_dealt)
	# EventBus.combatant_defeated.connect(_on_combatant_defeated)
	# EventBus.battle_event.connect(_on_battle_event)

func _play(sound: AudioStream) -> void:
	if not sound:
		return
	for p in players:
		if not p.playing:
			p.stream = sound
			p.play()
			return
	var temp = AudioStreamPlayer.new()
	temp.bus = "SFX"
	temp.stream = sound
	temp.finished.connect(func(): temp.queue_free())
	add_child(temp)
	temp.play()

# func _on_damage_dealt(_target: String, _amount: int) -> void:
# 	_play(library.hit_sound)

# func _on_combatant_defeated(_id: String) -> void:
# 	_play(library.death_sound)

# func _on_battle_event(meta: Dictionary) -> void:
# 	if meta.get("type") != "action":
# 		return
# 	_play(library.menu_click)



func play_menu_click() -> void:
	_play(library.menu_click)

func play_menu_open() -> void:
	_play(library.menu_open)

func play_interact() -> void:
	_play(library.interact_sound)

func play_attack_sound() -> void:
	_play(library.attack_sound)