class_name YieldLine
extends RefCounted
## One results line: one filled recipe slot of the plan (PRD bake-plan-slots).

var recipe: RecipeData
## Pastries planned in the slot.
var base: int = 0
## Bonus pastries from the shift grade.
var bonus: int = 0
## Pastries added by bakery upgrades (BakeryModifiers.extra_pastries_per_slot).
var upgrade_bonus: int = 0


func _init(p_recipe: RecipeData = null, p_base: int = 0, p_bonus: int = 0) -> void:
	recipe = p_recipe
	base = p_base
	bonus = p_bonus


## Pastries added to the inventory for this line.
func total() -> int:
	return base + bonus + upgrade_bonus
