class_name AnimationEventTrigger
extends Node
signal attack_hit()

## Called by the AnimationPlayer's Call Method track
func trigger_sound(animation_name: String) -> void:
	match animation_name:
		"attack":
			SFXManager.play_attack_sound()
			attack_hit.emit()
		# "hit":
		# 	SFXManager._play_sound(SFXManager.hit_sound)
		# "magic":
		# 	SFXManager._play_sound(SFXManager.magic_sound)
		# "death":
		# 	SFXManager._play_sound(SFXManager.death_sound)
		_:
			pass   # unknown sound – ignore
