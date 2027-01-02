extends GutTest
## Bakery data invariants: the shipped recipe book, the planning panel's onboarding tour steps and the spell book's
## familiar roster.
## Only checks that survive any tuning (loads, unique ids, references resolve).

const BOOK: RecipeBook = preload("res://data/recipe_book.tres")
const TOUR: TourSteps = preload("res://data/night_shift/tour_steps.tres")
const ROSTER_PATH := "res://data/familiars/familiar_roster.tres"



func test_recipe_book_is_well_formed() -> void:
	assert_false(BOOK.recipes.is_empty(), "there is something to bake")
	var known: Dictionary[StringName, bool] = {}
	for ingredient: IngredientData in BOOK.ingredients:
		assert_ne(ingredient.id, &"", "ingredient has an id")
		assert_false(known.has(ingredient.id), "unique ingredient %s" % ingredient.id)
		known[ingredient.id] = true
	var recipe_ids: Dictionary[StringName, bool] = {}
	for recipe: RecipeData in BOOK.recipes:
		assert_false(recipe_ids.has(recipe.id), "unique recipe %s" % recipe.id)
		recipe_ids[recipe.id] = true
		assert_false(recipe.ingredients.is_empty(), "%s needs something" % recipe.id)
		for need: IngredientAmount in recipe.ingredients:
			assert_not_null(need.ingredient, "%s: no empty ingredient slot" % recipe.id)
			if need.ingredient != null:
				assert_true(known.has(need.ingredient.id), "%s uses %s, which the book lists" % [recipe.id, need.ingredient.id])
			assert_gt(need.amount, 0)


## Owner rule (ADR a-recipe-takes-one-unit-of-one-ingredient-and-only-the-dream-cake-mixes): recipes take one ingredient;
## at most one takes more, and it needs a rare (or rarer) one.
func test_at_most_one_recipe_mixes_ingredients_and_it_needs_a_rare_one() -> void:
	var mixed: Array[StringName] = []
	for recipe: RecipeData in BOOK.recipes:
		var kinds: Dictionary[StringName, bool] = {}
		var rarest: int = IngredientData.Rarity.COMMON
		for need: IngredientAmount in recipe.ingredients:
			kinds[need.ingredient.id] = true
			rarest = maxi(rarest, need.ingredient.rarity)
		if kinds.size() > 1:
			mixed.append(recipe.id)
			assert_gte(rarest, IngredientData.Rarity.RARE, "%s mixes ingredients, so one is rare" % recipe.id)
	assert_lte(mixed.size(), 1, "at most one recipe mixes ingredients: %s" % [mixed])


## Owner rule (same ADR): one unit of one ingredient bakes one pastry (the one mixed recipe aside), and no ingredient of
## the book is without a recipe.
func test_every_recipe_takes_one_unit_and_every_ingredient_has_a_recipe() -> void:
	var used: Dictionary[StringName, bool] = {}
	for recipe: RecipeData in BOOK.recipes:
		for need: IngredientAmount in recipe.ingredients:
			used[need.ingredient.id] = true
		if recipe.ingredients.size() == 1:
			assert_eq(recipe.ingredients[0].amount, 1, "%s takes one unit" % recipe.id)
	for ingredient: IngredientData in BOOK.ingredients:
		assert_true(used.has(ingredient.id), "%s has a recipe" % ingredient.id)


## Every ingredient a recipe takes can be found: gathered (a weight above 0 at some depth) or dropped by a monster.
func test_every_recipe_ingredient_can_be_found() -> void:
	var dungeon := load("res://data/dungeon/dungeon_settings.tres") as DungeonSettings
	var found: Dictionary[StringName, bool] = {}
	for dir: String in ["res://data/enemies", "res://data/enemies/variants"]:
		if not DirAccess.dir_exists_absolute(dir):
			continue
		for file_name: String in DirAccess.get_files_at(dir):
			if file_name.ends_with(".tres"):
				var drop: IngredientData = load(dir.path_join(file_name)).get(&"drop_ingredient") as IngredientData
				if drop != null:
					found[drop.id] = true
	for ingredient: IngredientData in dungeon.drops().ingredients:
		for row: IngredientDepthRow in dungeon.drops().depth_rows:
			if ingredient.gather_weight > 0.0 and row.weight_of(ingredient.rarity) > 0.0:
				found[ingredient.id] = true
	for recipe: RecipeData in BOOK.recipes:
		for need: IngredientAmount in recipe.ingredients:
			assert_true(found.has(need.ingredient.id), "%s: %s can be found" % [recipe.id, need.ingredient.id])


func test_tour_steps_target_areas_the_planning_panel_registers() -> void:
	assert_false(TOUR.steps.is_empty(), "the tour has steps")
	var known: Array[StringName] = [PlanningPanel.AREA_RECIPE_LIST, PlanningPanel.AREA_PLAN, PlanningPanel.AREA_PASTRY_TIME]
	for step: TourStep in TOUR.steps:
		assert_not_null(step, "no empty step")
		if step == null:
			continue
		assert_has(known, step.area, "step area %s is a registered panel area" % step.area)
		assert_ne(step.line.strip_edges(), "", "step has a line")


func test_day_loop_configs_load() -> void:
	var settings: BakerySettings = load("res://data/bakery/bakery_settings.tres") as BakerySettings
	assert_not_null(settings)
	if settings != null:
		assert_true(settings.popularity_min <= settings.popularity_start
				and settings.popularity_start <= settings.popularity_max, "start popularity inside the range")
		assert_false(settings.guest_names.is_empty(), "guests have names")


func test_familiar_roster_is_well_formed() -> void:
	var roster: FamiliarRoster = load(ROSTER_PATH) as FamiliarRoster
	assert_not_null(roster, "the familiar roster loads")
	if roster == null:
		return
	assert_false(roster.familiars.is_empty(), "the roster lists familiars")
	var ids: Dictionary[StringName, bool] = {}
	var any_revealed: bool = false
	for familiar: FamiliarData in roster.familiars:
		assert_not_null(familiar, "no empty roster slot")
		if familiar == null:
			continue
		assert_ne(familiar.id, &"", "familiar has an id")
		assert_false(ids.has(familiar.id), "unique familiar %s" % familiar.id)
		ids[familiar.id] = true
		any_revealed = any_revealed or familiar.revealed
	var chosen: FamiliarData = roster.default_familiar()
	assert_not_null(chosen, "the book has a familiar to select")
	if chosen != null and any_revealed:
		assert_true(chosen.revealed, "the book selects a revealed familiar when there is one")
