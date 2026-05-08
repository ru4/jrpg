extends CanvasLayer

var fade_rect: ColorRect

func _ready() -> void:
	fade_rect = get_node_or_null("FadeRect")
	if not fade_rect:
		fade_rect = ColorRect.new()
		fade_rect.name = "FadeRect"
		fade_rect.color = Color.BLACK
		fade_rect.anchor_right = 1.0
		fade_rect.anchor_bottom = 1.0
		fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(fade_rect)
	fade_rect.modulate.a = 0.0


# Fade to black (alpha 0 → 1)
func fade_out(duration: float = 0.5) -> Tween:
	var tween = create_tween()
	tween.tween_property(fade_rect, "modulate:a", 1.0, duration)
	return tween


# Fade to clear (alpha 1 → 0)
func fade_in(duration: float = 0.5) -> Tween:
	var tween = create_tween()
	tween.tween_property(fade_rect, "modulate:a", 0.0, duration)
	return tween


# Async: wait for fade out
func fade_to_black(duration: float = 0.5) -> void:
	var t = fade_out(duration)
	if t: await t.finished

func fade_clear(duration: float = 0.5) -> void:
	var t = fade_in(duration)
	if t: await t.finished
	fade_rect.modulate.a = 0.0
