class_name YieldLine
extends RefCounted
## One results line (Night Shift SDD 14.2): every batch of one recipe merged.

var recipe: RecipeData
## Batches of [member recipe] in the plan.
var batches: int = 0
## Base pastries: base_yield * batches.
var base: int = 0
## Bonus pastries from the shift grade, summed over the batches.
var bonus: int = 0
## Pastries added by bakery upgrades (BakeryModifiers.extra_yield_per_batch), summed over the batches.
var upgrade_bonus: int = 0


func _init(p_recipe: RecipeData = null, p_batches: int = 0, p_base: int = 0, p_bonus: int = 0) -> void:
	recipe = p_recipe
	batches = p_batches
	base = p_base
	bonus = p_bonus


## Pastries added to the inventory for this line.
func total() -> int:
	return base + bonus + upgrade_bonus
