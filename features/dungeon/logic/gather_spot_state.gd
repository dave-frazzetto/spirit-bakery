class_name GatherSpotState
extends RefCounted
## Rules of one gathering spot (bush, tree, barrel), ADR gathering-spots-take-three-presses-each-giving-a-third: a spot
## holds [member yields] in all (one ingredient kind, a multiple of 3 units) and always takes exactly [constant PRESSES]
## presses; each press gives a third of it, the later presses any remainder (so an amount that is not a multiple of 3
## still adds up). Node-free.

## Presses every spot takes.
const PRESSES := 3

## Everything the spot gives over its presses.
var yields: Array[IngredientAmount] = []
var presses_left: int = PRESSES


func _init(spot_yields: Array[IngredientAmount] = []) -> void:
	yields = spot_yields


## [param amount] rounded up to the next multiple of [constant PRESSES] (a set per press); 0 stays 0.
static func round_up_to_sets(amount: int) -> int:
	if amount <= 0:
		return 0
	return ceili(amount / float(PRESSES)) * PRESSES


## What press number [param index] (0 = the first) of a spot holding [param total] units gives: a third, any remainder
## on the later presses, so the presses add up to [param total].
static func share(total: int, index: int) -> int:
	if total <= 0 or index < 0 or index >= PRESSES:
		return 0
	@warning_ignore("integer_division")
	return total * (index + 1) / PRESSES - total * index / PRESSES


## One press: returns the bundle (ingredient id -> count), empty once depleted.
func harvest() -> Dictionary[StringName, int]:
	var bundle: Dictionary[StringName, int] = next_bundle()
	if not is_depleted():
		presses_left -= 1
	return bundle


## What the next press gives (ingredient id -> count) without pressing; empty once depleted.
func next_bundle() -> Dictionary[StringName, int]:
	var bundle: Dictionary[StringName, int] = {}
	if is_depleted():
		return bundle
	var index: int = presses_made()
	for part: IngredientAmount in yields:
		if part == null or part.ingredient == null:
			continue
		var count: int = share(part.amount, index)
		if count > 0:
			bundle[part.ingredient.id] = bundle.get(part.ingredient.id, 0) + count
	return bundle


## Presses already made (0..[constant PRESSES]).
func presses_made() -> int:
	return PRESSES - clampi(presses_left, 0, PRESSES)


func is_depleted() -> bool:
	return presses_left <= 0
