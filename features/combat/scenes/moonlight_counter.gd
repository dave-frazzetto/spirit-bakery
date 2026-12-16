class_name MoonlightCounter
extends PanelContainer
## The witch's Moonlight (PRD moonlight-currency FR-15): a moon icon and a number next to the mana orbs. It shows 0 when
## the pool is empty, pulses when Moonlight comes in and dims when it is spent. Displays only what the scene tells it
## (the value of the event playback, never the live engine).

@export var moon_color: Color = Color(0.68, 0.82, 1.0)
## Colour of the icon and the number when the pool is empty.
@export var empty_color: Color = Color(0.45, 0.5, 0.62)
## Flash colour when Moonlight is gained.
@export var gain_flash: Color = Color(1.0, 1.0, 1.0)
## Brightness the counter drops to for a moment when Moonlight is spent.
@export_range(0.1, 1.0) var spend_dim: float = 0.45
## Size of the pulse on a gain (1.0 = none).
@export_range(1.0, 2.0) var pulse_scale: float = 1.3
@export_range(0.05, 2.0) var pulse_seconds: float = 0.45

@onready var _icon: CombatIcon = %Icon
@onready var _count_label: Label = %CountLabel

var _value: int = 0
var _tween: Tween


func _ready() -> void:
	pivot_offset = size * 0.5
	resized.connect(func() -> void: pivot_offset = size * 0.5)
	_show_value()


## Shows [param value] Moonlight. With [param animate], a rise pulses the counter and a fall dims it for a moment.
func show_moonlight(value: int, animate: bool = false) -> void:
	var before: int = _value
	_value = value
	_show_value()
	if not animate or not is_inside_tree() or value == before:
		return
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	if value > before:
		scale = Vector2.ONE * pulse_scale
		modulate = gain_flash
		_tween.set_parallel(true)
		_tween.tween_property(self, "scale", Vector2.ONE, pulse_seconds).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		_tween.tween_property(self, "modulate", Color.WHITE, pulse_seconds)
	else:
		scale = Vector2.ONE
		modulate = Color(spend_dim, spend_dim, spend_dim, 1.0)
		_tween.tween_property(self, "modulate", Color.WHITE, pulse_seconds * 1.5)


## The Moonlight shown (tests).
func get_shown_moonlight() -> int:
	return _value


func _show_value() -> void:
	var tint: Color = moon_color if _value > 0 else empty_color
	_icon.color = tint
	_count_label.text = str(_value)
	_count_label.add_theme_color_override(&"font_color", tint)
