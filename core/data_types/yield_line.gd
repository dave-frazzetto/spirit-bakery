class_name YieldLine
extends RefCounted
## One results line: one filled recipe slot of the plan, baked or jinxed (PRD bake-plan-slots, SDD 14).

var recipe: RecipeData
## Pastries planned in the slot.
var base: int = 0
## Pastries added by bakery upgrades (BakeryModifiers.extra_pastries_per_slot).
var upgrade_bonus: int = 0
## The slot's bake ended jinxed.
var jinxed: bool = false


func _init(p_recipe: RecipeData = null, p_base: int = 0, p_jinxed: bool = false) -> void:
	recipe = p_recipe
	base = p_base
	jinxed = p_jinxed


## Pastries added to the inventory for this line.
func total() -> int:
	return base + upgrade_bonus


## True when the whole line is jinxed, upgrade pastries included.
func is_jinxed() -> bool:
	return jinxed
