class_name TourStep
extends Resource
## One step of a guided UI tour (Night Shift SDD 15.4): which area to highlight
## and what the speaker says about it.

## Stable name of the area to highlight, as the screen registers it
## (planning panel: recipe_list, plan_area, pastry_time_button).
@export var area: StringName = &""
## Name shown in the speech box.
@export var speaker: String = "Obi"
## The line shown for this step.
@export_multiline var line: String = ""
