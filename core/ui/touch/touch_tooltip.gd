class_name TouchTooltip
extends CanvasLayer
## The tooltip bubble of touch mode: a long press on a control with tooltip text shows it above the finger
## (clamped into the screen) until the next press. Never takes the pointer. Shown by [method InputMode.show_tooltip].

## Gap between the finger and the bubble's bottom edge (the finger covers what is under it).
@export_range(0, 300) var finger_gap: float = 90.0
## Minimum distance from the screen edges.
@export_range(0, 100) var screen_margin: float = 16.0
## Widest the bubble gets before it wraps.
@export_range(200, 1600) var max_width: float = 900.0

@onready var _panel: PanelContainer = %Panel
@onready var _label: Label = %Label


func _ready() -> void:
	visible = false


func show_text(text: String, at: Vector2, font_size: int) -> void:
	_label.text = text
	_label.add_theme_font_size_override(&"font_size", font_size)
	_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_label.custom_minimum_size = Vector2.ZERO
	visible = true
	_panel.reset_size()
	if _panel.get_combined_minimum_size().x > max_width:
		_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_label.custom_minimum_size.x = max_width
		_panel.reset_size()
	var box: Vector2 = _panel.get_combined_minimum_size()
	_panel.size = box
	var screen: Rect2 = _panel.get_viewport_rect()
	var pos := Vector2(at.x - box.x * 0.5, at.y - finger_gap - box.y)
	if pos.y < screen.position.y + screen_margin:
		pos.y = at.y + finger_gap
	pos.x = clampf(pos.x, screen_margin, maxf(screen_margin, screen.size.x - screen_margin - box.x))
	pos.y = clampf(pos.y, screen_margin, maxf(screen_margin, screen.size.y - screen_margin - box.y))
	_panel.position = pos


func get_text() -> String:
	return _label.text
