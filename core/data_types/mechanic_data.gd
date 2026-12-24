class_name MechanicData
extends Resource
## One onboarded game mechanic in the onboarding catalogue (`data/onboarding/catalogue.tres`, ADR
## `onboarding-is-tagged-with-the-mechanics-it-teaches-from-one-catalogue`). Story beats, tours and the code onboardings
## of the catalogue name it by [member id] in their `teaches` list, so a change to the mechanic finds every onboarding
## that has to follow (`tools/onboarding/report.gd` prints them). Shared Resource: never changed at runtime.

## Stable id the onboardings tag (snake_case, e.g. &"moonlight_meter").
@export var id: StringName = &""
## One line: what the player has to learn.
@export_multiline var summary: String = ""
## Where the mechanic lives: the code and data files (or folders, ending in "/") that implement or tune it. A change
## to one of them is a change to the mechanic. Every path must exist (`test_onboarding_catalogue`).
@export var owner_paths: Array[String] = []
