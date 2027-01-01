class_name SleepButton
extends Button
## "Go to sleep" (PRD bakery-day-loop FR-2): a half-moon button for a top corner of the kitchen and the shop front.
## Pressing it asks no confirmation: [method DayCycle.sleep] settles the day (leftovers to the
## compost) and the player wakes up in [member wake_scene]. In touch mode a long press shows the tooltip, a tap sleeps.

## Width of one hint ring: one drawn pixel of the UI set.
const RING_PIXEL := 4.0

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

@export_group("Hint")
## Colour of the ring that breathes round the button while it is hinted.
@export var hint_color: Color = Color(1.0, 0.8235294, 0.24705882)
## Breaths per second of the hint ring.
@export_range(0.1, 4.0, 0.05) var hint_speed: float = 1.1

var _slept: bool = false
var _hint_on: bool = false
var _time: float = 0.0


func _ready() -> void:
	disabled = not enabled
	pressed.connect(go_to_sleep)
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
	if not _hint_on or not enabled:
		return
	# Square rings in whole steps, like the rest of the pixel-art UI.
	var breath: float = 0.5 + 0.5 * sin(_time * TAU * hint_speed)
	for i: int in 3:
		var out: float = (i + roundf(breath)) * RING_PIXEL
		draw_rect(Rect2(Vector2.ZERO, size).grow(out + RING_PIXEL * 0.5), Color(hint_color, lerpf(0.4, 1.0, breath) / (i + 1)), false, RING_PIXEL)
