class_name ShiftClock
extends PanelContainer
## The cafe shift's small clock in a corner of the shop front's HUD (ADR
## the-cafe-shift-is-two-hands-trays-and-a-two-minute-clock): a disc that empties as the shift runs down and the time
## left as m:ss. It shows only while a session runs; the shop front feeds it from [method CafeSession.time_left]
## every frame, so it stops whenever the session does (game menu, onboarding). Presentation only.

## Seconds left from which the time turns to [member warning_colour] (a soft hint, not an alarm).
@export_range(0.0, 120.0, 1.0) var warning_seconds: float = 20.0
@export var text_colour: String = "Bakery warm light"
@export var warning_colour: String = "Moonlight yellow base"

@onready var _disc: PatienceClock = %Disc
@onready var _time: Label = %TimeLabel


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Shows [param seconds_left] of the shift; [param ratio] is the share left (1 full, 0 over).
func show_time(seconds_left: float, ratio: float) -> void:
	visible = true
	_disc.ratio = ratio
	var whole: int = ceili(maxf(seconds_left, 0.0))
	_time.text = "%d:%02d" % [whole / 60, whole % 60]
	_time.add_theme_color_override(&"font_color", PixelBatch.colour(warning_colour if seconds_left <= warning_seconds else text_colour))


## The time shown (tests).
func time_text() -> String:
	return _time.text if visible else ""
