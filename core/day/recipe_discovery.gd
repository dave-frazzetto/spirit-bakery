class_name RecipeDiscovery
extends RefCounted
## Recipes unlock from what the player can bake (PRD ingredient-discovery, ADR
## a-recipe-appears-once-the-pantry-covers-one-pastry-and-recipes-take-one-ingredient-besides-substance). Node-free
## static rules over [member GameState.ingredients] and [member GameState.recipes_seen].
##
## - A recipe is KNOWN once the pantry covers one pastry of it (Substance counts like any ingredient), and stays known
##   for good once it has appeared in the book, whatever the pantry holds later.
## - A known recipe the spell book has not shown yet is DUE: the book plays its appearance, one recipe at a time, then
##   calls [method announce]. From then on it shows, with a "new" mark until [method mark_looked_at].
## - A new game knows nothing (an empty recipe book); an old save loads with everything discovered and seen.

const INGREDIENT_DIR := "res://data/ingredients"


static func is_discovered(ingredient_id: StringName) -> bool:
	return GameState.discovered_ingredients.has(ingredient_id)


## True when [param recipe] has already appeared in the book, or the pantry covers one pastry of it now.
static func is_known(recipe: RecipeData) -> bool:
	return recipe != null and (GameState.recipes_seen.has(recipe.id) or pantry_covers(recipe))


## True when the pantry holds everything one pastry of [param recipe] takes (a recipe with no ingredients is covered).
static func pantry_covers(recipe: RecipeData) -> bool:
	if recipe == null:
		return false
	for part: IngredientAmount in recipe.ingredients:
		if part != null and part.ingredient != null \
				and GameState.get_ingredient_count(part.ingredient.id) < part.amount:
			return false
	return true


## The known recipes of [param recipes], in their order.
static func known(recipes: Array[RecipeData]) -> Array[RecipeData]:
	var out: Array[RecipeData] = []
	for recipe: RecipeData in recipes:
		if is_known(recipe):
			out.append(recipe)
	return out


## True when [param recipe]'s appearance has played: the book shows its row.
static func is_shown(recipe: RecipeData) -> bool:
	return recipe != null and GameState.recipes_seen.has(recipe.id)


## The known recipes whose appearance has not played yet, in the order of [param recipes].
static func due(recipes: Array[RecipeData]) -> Array[RecipeData]:
	var out: Array[RecipeData] = []
	for recipe: RecipeData in recipes:
		if is_known(recipe) and not GameState.recipes_seen.has(recipe.id):
			out.append(recipe)
	return out


## The book played [param recipe_id]'s appearance: it shows from now on, marked "new".
static func announce(recipe_id: StringName) -> void:
	if recipe_id != &"" and not GameState.recipes_seen.has(recipe_id):
		GameState.recipes_seen[recipe_id] = false


## True while a shown recipe still carries its "new" mark.
static func is_new(recipe_id: StringName) -> bool:
	return GameState.recipes_seen.has(recipe_id) and not GameState.recipes_seen[recipe_id]


## The player looked at [param recipe_id] (hovered, tapped or planned it): the "new" mark goes.
static func mark_looked_at(recipe_id: StringName) -> void:
	if GameState.recipes_seen.has(recipe_id):
		GameState.recipes_seen[recipe_id] = true


## Debug (end game, Jump to day): every ingredient discovered and every recipe of [param recipes] shown and looked
## at, so nothing animates.
static func discover_all_quietly(recipes: Array[RecipeData]) -> void:
	for id: StringName in all_ingredients().keys():
		if not GameState.discovered_ingredients.has(id):
			GameState.discovered_ingredients.append(id)
	for recipe: RecipeData in recipes:
		if recipe != null and recipe.id != &"":
			GameState.recipes_seen[recipe.id] = true


## Every ingredient of the recipe book and of data/ingredients, id -> [IngredientData].
static func all_ingredients() -> Dictionary[StringName, IngredientData]:
	var out: Dictionary[StringName, IngredientData] = {}
	for ingredient: IngredientData in DayCycle.book().ingredients:
		if ingredient != null and ingredient.id != &"":
			out[ingredient.id] = ingredient
	for file: String in DirAccess.get_files_at(INGREDIENT_DIR):
		var file_name: String = file.trim_suffix(".remap")
		if not file_name.ends_with(".tres"):
			continue
		var ingredient: IngredientData = load("%s/%s" % [INGREDIENT_DIR, file_name]) as IngredientData
		if ingredient != null and ingredient.id != &"" and not out.has(ingredient.id):
			out[ingredient.id] = ingredient
	return out


## The [IngredientData] of [param id], or null.
static func ingredient(id: StringName) -> IngredientData:
	return all_ingredients().get(id)
