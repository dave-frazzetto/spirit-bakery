class_name GatherSpotState
extends RefCounted
## Rules of one gathering spot (bush, tree, barrel): every press gives the same
## ingredients until the presses run out. Node-free.

## Ingredients given per press.
var yields: Array[IngredientAmount] = []
## Total presses the spot allows.
var presses: int = 1
var presses_left: int = 1


func _init(spot_yields: Array[IngredientAmount] = [], total_presses: int = 1) -> void:
	yields = spot_yields
	presses = maxi(total_presses, 0)
	presses_left = presses


## One press: returns the bundle (ingredient id -> count), empty once depleted.
func harvest() -> Dictionary[StringName, int]:
	var bundle: Dictionary[StringName, int] = {}
	if is_depleted():
		return bundle
	presses_left -= 1
	for part: IngredientAmount in yields:
		if part != null and part.ingredient != null and part.amount > 0:
			bundle[part.ingredient.id] = bundle.get(part.ingredient.id, 0) + part.amount
	return bundle


func is_depleted() -> bool:
	return presses_left <= 0
