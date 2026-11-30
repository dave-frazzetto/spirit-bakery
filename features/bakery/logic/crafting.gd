class_name Crafting
extends RefCounted
## Node-free crafting rules (SDD 9.5). Inventories are plain dictionaries
## (ingredient id -> count) so the rules can be unit tested without GameState;
## [method craft] applies them to GameState.


## Ingredient id -> amount needed for [param recipe] (duplicate entries summed).
static func required(recipe: RecipeData) -> Dictionary[StringName, int]:
	return GameState.amounts_to_bundle(recipe.ingredients)


## Ingredient id -> how many are still missing; empty when the recipe is affordable.
static func missing(recipe: RecipeData, inventory: Dictionary) -> Dictionary[StringName, int]:
	var result: Dictionary[StringName, int] = {}
	var need: Dictionary[StringName, int] = required(recipe)
	for id: StringName in need:
		var short: int = need[id] - int(inventory.get(id, 0))
		if short > 0:
			result[id] = short
	return result


static func can_craft(recipe: RecipeData, inventory: Dictionary) -> bool:
	return recipe != null and not recipe.ingredients.is_empty() and missing(recipe, inventory).is_empty()


## Crafts [param recipe] from GameState: removes the ingredients atomically, adds
## one crafted good and emits EventBus.good_crafted. Returns false (and changes
## nothing) when the recipe is not affordable.
static func craft(recipe: RecipeData) -> bool:
	if not can_craft(recipe, GameState.ingredients):
		return false
	if not GameState.remove_ingredients(required(recipe)):
		return false
	GameState.add_crafted_good(recipe.id)
	EventBus.good_crafted.emit(recipe.id)
	return true
