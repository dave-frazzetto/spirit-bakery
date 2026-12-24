class_name EspressoTourPlan
extends RefCounted
## Which parts of the espresso onboarding demo play when the espresso overlay opens (PRD cafe-and-popularity FR-31):
## the espresso part the first time the machine is used, the milk part the first time it is used with the Milk
## Steamer owned; both back to back when both are new. Each part plays once per game: its story flag is set as soon
## as it starts (skipping counts as seen). Node-free: the host reads the flags from [GameState] and sets them.

enum Part { ESPRESSO, MILK }

# Onboarding: espresso_tour (data/onboarding/catalogue.tres)
## Story flag of the espresso part (grind, load, place, brew, Done).
const ESPRESSO_SEEN := &"espresso_tour_seen"
# Onboarding: milk_tour (data/onboarding/catalogue.tres)
## Story flag of the milk part (fill, steam, pour, latte art, Confirm).
const MILK_SEEN := &"milk_tour_seen"


## The parts to play, in order: [param milk_steamer] is the Milk Steamer owned, [param espresso_seen] and
## [param milk_seen] the two flags.
static func parts(milk_steamer: bool, espresso_seen: bool, milk_seen: bool) -> Array[Part]:
	var result: Array[Part] = []
	if not espresso_seen:
		result.append(Part.ESPRESSO)
	if milk_steamer and not milk_seen:
		result.append(Part.MILK)
	return result


## The story flag of [param part].
static func flag_for(part: Part) -> StringName:
	return MILK_SEEN if part == Part.MILK else ESPRESSO_SEEN
