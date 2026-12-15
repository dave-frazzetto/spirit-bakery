class_name PawButton
extends Control
## Obi's Paw in the fight (star "Obi's Paw"): a paw print by Obi with the uses left. Click or tap it during the
## player's turn to arm it (the next card costs 0 mana); click again to take it back. It glows while armed. It only
## displays what the combat scene tells it ([method show_state]) and reports clicks with [signal pressed].

signal pressed()

## Disc, paw pad and text colours.
@export var disc_color: Color = Color(0.16, 0.1, 0.25, 0.92)
@export var ready_color: Color = Color(0.95, 0.82, 0.45)
@export var armed_color: Color = Color(1.0, 0.95, 0.6)
@export var spent_color: Color = Color(0.5, 0.46, 0.55)
## Colour of the glow rings while armed.
@export var glow_color: Color = Color(1.0, 0.85, 0.35, 0.8)
## Glow pulses per second while armed.
@export_range(0.1, 5.0) var glow_speed: float = 1.6
@export_range(40, 200) var diameter: float = 96.0
## Font size of the uses counter.
@export_range(22, 64) var counter_font_size: int = 30

var _charges: int = 0
var _armed: bool = false
var _usable: bool = false
var _time: float = 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(diameter + 24.0, diameter + 24.0)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = "Obi's Paw: click, then the next card costs 0 mana"
	set_process(false)


## [param charges]: uses left (an armed one not counted), [param armed], [param usable]: it is the player's turn.
func show_state(charges: int, armed: bool, usable: bool) -> void:
	_charges = charges
	_armed = armed
	_usable = usable
	set_process(armed)
	queue_redraw()


func is_armed() -> bool:
	return _armed


func get_charges() -> int:
	return _charges


## Whether a click would do something now (armed: take it back; ready: arm it).
func is_clickable() -> bool:
	return _usable and (_armed or _charges > 0)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT and click.pressed and is_clickable():
		pressed.emit()
		accept_event()


func _draw() -> void:
	var centre: Vector2 = size * 0.5
	var radius: float = diameter * 0.5
	if _armed:
		var pulse: float = 0.5 + 0.5 * sin(_time * TAU * glow_speed)
		for i: int in 3:
			var ring: Color = glow_color
			ring.a *= (0.55 - 0.15 * i) * (0.5 + 0.5 * pulse)
			draw_circle(centre, radius + 4.0 + i * 5.0 + pulse * 4.0, ring)
	draw_circle(centre, radius, disc_color)
	var tint: Color = armed_color if _armed else (ready_color if _charges > 0 else spent_color)
	if not _usable and not _armed:
		tint = tint.darkened(0.35)
	draw_arc(centre, radius, 0.0, TAU, 40, tint, 3.0, true)
	# The paw: a palm pad and four toes.
	draw_circle(centre + Vector2(0.0, radius * 0.18), radius * 0.3, tint)
	for toe: Vector2 in [Vector2(-0.42, -0.1), Vector2(-0.16, -0.38), Vector2(0.16, -0.38), Vector2(0.42, -0.1)]:
		draw_circle(centre + toe * radius, radius * 0.13, tint)
	# The uses left, under the paw.
	var font: Font = get_theme_default_font()
	var text: String = "x%d" % _charges if not _armed else "ARMED"
	var font_size: int = counter_font_size if not _armed else maxi(counter_font_size - 10, 22)
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var at := Vector2(centre.x - width * 0.5, centre.y + radius + 2.0 + font_size * 0.8)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, Color(0.02, 0.01, 0.04))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, tint)
