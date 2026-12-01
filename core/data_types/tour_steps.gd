class_name TourSteps
extends Resource
## An ordered guided tour (Night Shift SDD 15.4), for example
## `data/night_shift/tour_steps.tres`. Designers add, remove or reword steps here.

## Steps in play order.
@export var steps: Array[TourStep] = []
