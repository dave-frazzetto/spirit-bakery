class_name SleepButton
extends Button
## "Go to sleep" (PRD bakery-day-loop FR-2): a half-moon button for a top corner of the kitchen and the shop front.
## Pressing it asks no confirmation: [method DayCycle.sleep] settles the day (leftovers to the
## compost) and the player wakes up in [member wake_scene]. The moon is drawn (no font glyph), so
## it renders the same on every platform. In touch mode a long press shows the tooltip, a tap sleeps.

## Emitted right after the day was settled, before routing.
signal slept(summary: DaySummary)

## Scene id the player wakes up in.
@export var wake_scene: StringName = &"bakery"
## False greys the button out and ignores presses (e.g. while a scene must not be left).
@export var enabled: bool = true:
	set(value):
		enabled = value
		disabled = not enabled
		queue_redraw()
@export var moon_color: Color = Color(1.0, 0.95, 0.7):
	set(value):
		moon_color = value
		queue_redraw()
## Moon colour while the pointer is over the button.
@export var moon_hover_color: Color = Color(1.0, 1.0, 0.88)
## Alpha of the moon while disabled.
@export_range(0.1, 1.0) var disabled_alpha: float = 0.35
## How much of the moon the shadow disc covers (0: full moon, 1: none left).
@export_range(0.2, 0.9) var bite: float = 0.55
@export_group("Hint")
## Colour of the ring that breathes round the button while it is hinted.
@export var hint_color: Color = Color(1.0, 0.86, 0.4)
## Breaths per second of the hint ring.
@export_range(0.1, 4.0, 0.05) var hint_speed: float = 1.1

var _slept: bool = false
var _hint_on: bool = false
var _time: float = 0.0


func _ready() -> void:
	disabled = not enabled
	pressed.connect(go_to_sleep)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	set_process(_hint_on)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


## A breathing golden ring round the button that says "press me" (off by default).
func set_hint(on: bool) -> void:
	_hint_on = on
	set_process(on)
	queue_redraw()


func is_hint_on() -> bool:
	return _hint_on


## Ends the day and wakes up in [member wake_scene]. Returns the day's summary (null when disabled).
func go_to_sleep() -> DaySummary:
	# Guard re-entry: a double click, or a press while another scene switch is pending, must not end two days.
	if not enabled or _slept or SceneRouter.is_changing():
		return null
	_slept = true
	var summary: DaySummary = DayCycle.sleep()
	slept.emit(summary)
	SceneRouter.goto(wake_scene)
	return summary


func _draw() -> void:
	var centre: Vector2 = size * 0.5
	var radius: float = minf(size.x, size.y) * 0.36
	if _hint_on and enabled:
		var breath: float = 0.5 + 0.5 * sin(_time * TAU * hint_speed)
		var edge: float = minf(size.x, size.y) * 0.5
		for i: int in 4:
			draw_arc(centre, edge + 2.0 + i * 3.0 * (0.6 + breath), 0.0, TAU, 48,
					Color(hint_color, lerpf(0.35, 1.0, breath) / (i + 1)), 4.0, true)
	var color: Color = moon_hover_color if is_hovered() and enabled else moon_color
	if not enabled:
		color.a *= disabled_alpha
	var moon: PackedVector2Array = _circle(centre, radius)
	var shadow: PackedVector2Array = _circle(centre + Vector2(radius * bite, -radius * 0.28), radius * 0.92)
	# The shadow disc crosses the moon's edge, so the clip is one crescent and never has a hole.
	for part: PackedVector2Array in Geometry2D.clip_polygons(moon, shadow):
		draw_colored_polygon(part, color)


static func _circle(centre: Vector2, radius: float, points: int = 40) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in points:
		out.append(centre + Vector2.from_angle(TAU * i / points) * radius)
	return out
