class_name PlanSlot
extends RefCounted
## One recipe slot of tonight's bake plan (PRD bake-plan-slots): a recipe and how many pastries of it to bake. One
## pastry takes the recipe's ingredients once. An empty slot has no recipe and a count of 0.

var recipe: RecipeData = null
var count: int = 0


func _init(p_recipe: RecipeData = null, p_count: int = 0) -> void:
	recipe = p_recipe
	count = p_count if p_recipe != null else 0


func is_empty() -> bool:
	return recipe == null or count <= 0


## Obols the slot's pastries are worth at the recipe's price.
func worth() -> int:
	return 0 if is_empty() else recipe.walk_in_price * count


func copy() -> PlanSlot:
	return PlanSlot.new(recipe, count)
