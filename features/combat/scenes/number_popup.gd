class_name NumberPopup
extends Label
## A floating number ("-6", "+4 block") that drifts up and fades out, then frees itself.


## Starts the animation. [param duration] <= 0 frees the popup at once (instant playback).
func start(popup_text: String, popup_color: Color, duration: float, rise: float = 70.0) -> void:
	text = popup_text
	add_theme_color_override(&"font_color", popup_color)
	add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.9))
	if duration <= 0.0:
		queue_free()
		return
	var tween: Tween = create_tween().set_parallel(true)
	tween.tween_property(self, "position:y", position.y - rise, duration).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate:a", 0.0, duration * 0.4).set_delay(duration * 0.6)
	tween.chain().tween_callback(queue_free)
