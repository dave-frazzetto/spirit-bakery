class_name ShiftPlan
extends RefCounted
## The batches chosen for one night shift (Night Shift SDD 11.7). Built by
## [ShiftPlanner], handed to the Pastry Time scene through
## [code]GameState.pending_shift[/code]. Its ingredients stay in the inventory
## until [NightShift] applies the finished shift.

## One entry per batch, in plan order. The same recipe may appear more than once.
var batches: Array[RecipeData] = []


func _init(initial: Array[RecipeData] = []) -> void:
	batches = initial.duplicate()


## Slots used by all batches.
func used_slots() -> int:
	var total: int = 0
	for recipe: RecipeData in batches:
		total += recipe.slot_cost
	return total


## Ingredient id -> amount needed by all batches together.
func reserved_ingredients() -> Dictionary[StringName, int]:
	var total: Dictionary[StringName, int] = {}
	for recipe: RecipeData in batches:
		var need: Dictionary[StringName, int] = GameState.amounts_to_bundle(recipe.ingredients)
		for id: StringName in need:
			total[id] = total.get(id, 0) + need[id]
	return total


func is_empty() -> bool:
	return batches.is_empty()
