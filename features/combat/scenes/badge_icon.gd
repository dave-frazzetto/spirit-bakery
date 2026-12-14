class_name BadgeIcon
extends Control
## The shared icon + number badge: an icon (texture or placeholder shape) on a dark plate with a count in the
## corner and a tooltip. Enemy intents use it now; statuses (after slice 1) and traits such as on-death, shield
## charges and Swell (slice 3) are meant to reuse it with the same tooltip.

## Size of the badge (pixels).
@export var icon_size: Vector2 = Vector2(40, 40):
	set(value):
		icon_size = value
		custom_minimum_size = value
## Font size of the count.
@export_range(8, 48) var count_font_size: int = 22:
	set(value):
		count_font_size = value
		if is_node_ready():
			_count.add_theme_font_size_override(&"font_size", value)

## While true the tooltip is empty (the combat scene hides tooltips mid-animation or while dragging).
var tooltips_suppressed: bool = false
## Mouse play: a click on the badge hides its tooltip until the pointer leaves it.
var _clicked_away: bool = false

@onready var _plate: Panel = %Plate
@onready var _art: TextureRect = %Art
@onready var _placeholder: CombatIcon = %Placeholder
@onready var _count: Label = %Count


func _ready() -> void:
	custom_minimum_size = icon_size
	mouse_exited.connect(func() -> void: _clicked_away = false)
	_count.add_theme_font_size_override(&"font_size", count_font_size)


## Shows [param texture] when given, else the placeholder [param shape] in [param color].
func show_icon(texture: Texture2D, shape: CombatIcon.Shape, color: Color) -> void:
	_art.texture = texture
	_art.visible = texture != null
	_placeholder.visible = texture == null
	_placeholder.shape = shape
	_placeholder.color = color


## The number in the corner; below 0 hides it.
func set_count(value: int) -> void:
	_count.visible = value >= 0
	_count.text = str(value)


func set_tip(text: String) -> void:
	tooltip_text = text


func _get_tooltip(_at: Vector2) -> String:
	return "" if tooltips_suppressed or _clicked_away else tooltip_text


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and not InputMode.is_touch():
		_clicked_away = true


## Outline of the count and the plate behind the icon.
func apply_badge_style(outline_color: Color, outline_size: int, plate: StyleBox) -> void:
	_count.add_theme_color_override(&"font_outline_color", outline_color)
	_count.add_theme_constant_override(&"outline_size", outline_size)
	_plate.add_theme_stylebox_override(&"panel", plate)
