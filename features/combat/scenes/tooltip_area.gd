class_name TooltipArea
extends Control
## An invisible hover area that only carries a tooltip (the enemy's next action over its body). It passes the
## pointer on, so cards dropped on the enemy still land, and it is silent while [member suppressed] (dragging a card), and
## after a click until the pointer leaves it.

## While true the tooltip is empty.
var suppressed: bool = false
## Mouse play: a click on the area hides its tooltip until the pointer leaves it.
var _clicked_away: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_exited.connect(func() -> void: _clicked_away = false)


func _get_tooltip(_at: Vector2) -> String:
	return "" if suppressed or _clicked_away else tooltip_text


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and not InputMode.is_touch():
		_clicked_away = true
