class_name TooltipArea
extends Control
## An invisible hover area that only carries a tooltip (the enemy's next action over its body). It passes the
## pointer on, so cards dropped on the enemy still land, and it is silent while [member suppressed] (dragging a card).

## While true the tooltip is empty.
var suppressed: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS


func _get_tooltip(_at: Vector2) -> String:
	return "" if suppressed else tooltip_text
