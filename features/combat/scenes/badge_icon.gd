class_name BadgeIcon
extends Control
## The shared icon + number badge: an icon (texture or placeholder shape) on a dark plate with a count in the
## corner and a tooltip. Enemy intents use it now; statuses (after slice 1) and traits such as on-death, shield
## charges and Swell (slice 3) are meant to reuse it with the same tooltip.

## Size of the badge (pixels).
@export var icon_size: Vector2 = Vector2(40, 40):
	set(value):
		icon_size = value
		if is_node_ready():
			_fit_count()
		else:
			custom_minimum_size = value
## Statuses: a count of two or more digits widens the badge to the right, so the number covers no more of the icon than
## one digit does.
@export var widens_for_count: bool = false:
	set(value):
		widens_for_count = value
		if is_node_ready():
			_fit_count()

## While true the tooltip is empty (the combat scene hides tooltips mid-animation or while dragging).
var tooltips_suppressed: bool = false
## Mouse play: a click on the badge hides its tooltip until the pointer leaves it.
var _clicked_away: bool = false
## Space between the placeholder shape and the right edge of the icon (from the scene).
var _placeholder_margin: float = 0.0

@onready var _plate: Panel = %Plate
@onready var _art: TextureRect = %Art
@onready var _placeholder: CombatIcon = %Placeholder
@onready var _count: Label = %Count


func _ready() -> void:
	mouse_exited.connect(func() -> void: _clicked_away = false)
	_count.theme_type_variation = TextStyle.label_type(TextStyle.Role.SMALL)
	_placeholder_margin = -_placeholder.offset_right
	_fit_count()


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
	_fit_count()


## Sizes the badge: the icon, plus the room every digit after the first needs ([member widens_for_count]).
func _fit_count() -> void:
	var extra: float = 0.0
	if widens_for_count and _count.visible and _count.text.length() > 1:
		var font: Font = _count.get_theme_font(&"font")
		var font_size: int = _count.get_theme_font_size(&"font_size")
		extra = ceilf(font.get_string_size(_count.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
				- font.get_string_size(_count.text.right(1), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	custom_minimum_size = icon_size + Vector2(extra, 0.0)
	_art.offset_right = -extra
	_placeholder.offset_right = -_placeholder_margin - extra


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
