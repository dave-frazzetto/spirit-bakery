class_name GatherSpotState
extends RefCounted
## Rules of one gathering spot (bush, tree, barrel), ADR one-press-gives-one-ingredient-and-a-room-s-spots-share-its-total:
## a spot holds [member yields] in all (one ingredient kind, 1 to 3 units) and every press gives exactly ONE unit, so it
## takes as many presses as it holds units. The first room's supply spots may hold more. Node-free.

## Everything the spot gives over its presses.
var yields: Array[IngredientAmount] = []
var presses_left: int = 0


func _init(spot_yields: Array[IngredientAmount] = []) -> void:
	yields = spot_yields
	presses_left = total()


## The units the spot holds when untouched, which are also the presses it takes.
func total() -> int:
	var units: int = 0
	for part: IngredientAmount in yields:
		if _gives(part):
			units += part.amount
	return units


## Sets the presses left (a resumed spot), clamped to 0..[method total].
func resume(count: int) -> void:
	presses_left = clampi(count, 0, total())


## One press: returns the bundle (ingredient id -> 1), empty once depleted.
func harvest() -> Dictionary[StringName, int]:
	var bundle: Dictionary[StringName, int] = next_bundle()
	if not is_depleted():
		presses_left -= 1
	return bundle


## What the next press gives (ingredient id -> 1) without pressing; empty once depleted. With several kinds, the first
## one is emptied before the next.
func next_bundle() -> Dictionary[StringName, int]:
	var bundle: Dictionary[StringName, int] = {}
	if is_depleted():
		return bundle
	var index: int = presses_made()
	for part: IngredientAmount in yields:
		if not _gives(part):
			continue
		if index < part.amount:
			bundle[part.ingredient.id] = 1
			return bundle
		index -= part.amount
	return bundle


## Presses already made (0..[method total]).
func presses_made() -> int:
	return total() - presses_left


func is_depleted() -> bool:
	return presses_left <= 0


static func _gives(part: IngredientAmount) -> bool:
	return part != null and part.ingredient != null and part.amount > 0
