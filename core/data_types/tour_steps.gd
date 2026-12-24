class_name TourSteps
extends Resource
## An ordered guided tour (Night Shift SDD 15.4), for example
## `data/night_shift/tour_steps.tres`. Designers add, remove or reword steps here.

## The mechanics it teaches, ids of the onboarding catalogue (`data/onboarding/catalogue.tres`), at least one
## (`test_onboarding_catalogue`). When a tagged mechanic changes, the steps change with it.
@export var teaches: Array[StringName] = []
## Steps in play order.
@export var steps: Array[TourStep] = []
