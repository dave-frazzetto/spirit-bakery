class_name OnboardingCatalogue
extends Resource
## Every onboarded mechanic and every code onboarding, in one designer file: `data/onboarding/catalogue.tres` (ADR
## `onboarding-is-tagged-with-the-mechanics-it-teaches-from-one-catalogue`). Story beats (`data/story`) and tours
## ([TourSteps]) tag the mechanics they teach themselves; [OnboardingIndex] gathers all of it. Rule (CLAUDE.md
## "Onboarding follows mechanics"): a change to a mechanic updates every onboarding tagged with its id in the same PR.

## The mechanics, in reading order.
@export var mechanics: Array[MechanicData] = []
## The onboardings that are neither a story beat nor a tour file.
@export var onboardings: Array[OnboardingEntry] = []


## The mechanic with [param id], or null.
func mechanic(id: StringName) -> MechanicData:
	for m: MechanicData in mechanics:
		if m != null and m.id == id:
			return m
	return null


func has_mechanic(id: StringName) -> bool:
	return mechanic(id) != null


## Every mechanic id, in order.
func mechanic_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for m: MechanicData in mechanics:
		if m != null:
			out.append(m.id)
	return out
