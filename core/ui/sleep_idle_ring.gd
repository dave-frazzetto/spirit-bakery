class_name SleepIdleRing
extends Node
## Lights the Go to sleep moon's ring when the player seems stuck: the day is spent and nothing was pressed for
## [member BakerySettings.sleep_hint_idle_seconds] ([method SleepHint.ring_due]). Quiet on purpose: no line, no sound;
## once lit the ring stays until the scene changes. A child of [DayHud], so the bakery and the shop front share it.
## The idle time is transient (a new scene starts it again) and only counts while the moon is enabled and on screen,
## the tree is not paused (the game menu) and the host has not [member blocked] it (a panel, a tour, a dialogue).
## Any key, mouse button, touch or joypad button, or anything held (walking), starts the count again.
# Onboarding: sleep_moon_ring (data/onboarding/catalogue.tres)

## The moon this ring lights.
@export var sleep_button: SleepButton
## Set by the host while something covers the room (a panel, a tour, a dialogue): no counting, the count restarts.
var blocked: bool = false

var _idle: float = 0.0


func _process(delta: float) -> void:
	if sleep_button == null or sleep_button.is_hint_on():
		return
	if blocked or not sleep_button.enabled or not sleep_button.is_visible_in_tree() or Input.is_anything_pressed() \
			or not SleepHint.day_is_spent():
		_idle = 0.0
		return
	_idle += delta
	if SleepHint.ring_due(_idle):
		sleep_button.set_hint(true)


func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch \
			or event is InputEventJoypadButton:
		if event.is_pressed():
			_idle = 0.0


## Seconds counted so far (tests, probes).
func idle_seconds() -> float:
	return _idle
