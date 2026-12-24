class_name OnboardingEntry
extends Resource
## An onboarding that is not a story beat or a [TourSteps] file (those carry their own `teaches` list): a reveal, a
## glow, a ghost-hand demo, a first-time rule written in code. The code that plays it carries the marker comment
## [code]# Onboarding: <id>[/code] in one of [member owner_paths], so the code and its catalogue entry find each other
## (`test_onboarding_catalogue` checks both ways). Lives in `data/onboarding/catalogue.tres`.

## Stable id, used by the code's marker comment.
@export var id: StringName = &""
## What the player sees, in one line.
@export_multiline var summary: String = ""
## The [member MechanicData.id]s it teaches (at least one).
@export var teaches: Array[StringName] = []
## The code and data that play it; one of them holds the marker comment.
@export var owner_paths: Array[String] = []
## The story flag that records it was shown, when it has one (for readers; the code owns it).
@export var flag: StringName = &""
