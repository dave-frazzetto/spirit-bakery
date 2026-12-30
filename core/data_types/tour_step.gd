class_name TourStep
extends Resource
## One step of a guided UI tour (Night Shift SDD 15.4): which area to highlight
## and what the speaker says about it.

## Stable name of the area to highlight, as the screen registers it
## (planning panel: recipe_list, plan_area, pastry_time_button; shop front: pastries, sign, bubble, counter, table,
## familiar, sleep; bakery: sleep).
@export var area: StringName = &""
## Name shown in the speech box.
@export var speaker: String = "Obi"
## The line shown for this step.
@export_multiline var line: String = ""
## The line on a touch screen ([InputMode]), when it differs (empty: [member line]).
@export_multiline var touch_line: String = ""
## True: a click on the highlighted area ends the tour and uses the thing itself (e.g. the Go to sleep moon); a click
## elsewhere only goes on.
@export var press_target: bool = false


## The line for the current input mode.
func get_line() -> String:
	return touch_line if InputMode.is_touch() and not touch_line.is_empty() else line
