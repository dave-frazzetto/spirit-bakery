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


func test_tour_steps_target_areas_the_planning_panel_registers() -> void:
	assert_false(TOUR.steps.is_empty(), "the tour has steps")
	var known: Array[StringName] = [PlanningPanel.AREA_RECIPE_LIST, PlanningPanel.AREA_PLAN, PlanningPanel.AREA_PASTRY_TIME]
	for step: TourStep in TOUR.steps:
		assert_not_null(step, "no empty step")
		if step == null:
			continue
		assert_has(known, step.area, "step area %s is a registered panel area" % step.area)
		assert_ne(step.line.strip_edges(), "", "step has a line")


func test_day_loop_configs_load_and_something_can_be_ordered() -> void:
	var orders: OrdersConfig = load("res://data/bakery/orders_config.tres") as OrdersConfig
	var settings: BakerySettings = load("res://data/bakery/bakery_settings.tres") as BakerySettings
	assert_not_null(orders)
	assert_not_null(settings)
	if settings != null:
		assert_true(settings.popularity_min <= settings.popularity_start
				and settings.popularity_start <= settings.popularity_max, "start popularity inside the range")
		assert_true(settings.popularity_tier_mid_from <= settings.popularity_tier_high_from, "popularity tiers ordered")
		assert_true(settings.cost_tier_mid_from <= settings.cost_tier_high_from, "cost tiers ordered")
		assert_eq(settings.tier_names.size(), Popularity.Tier.size(), "one word per tier")
	if orders == null:
		return
	assert_true(orders.min_orders <= orders.max_orders, "order count range")
	assert_true(orders.min_slots_needed <= orders.max_slots_needed, "slot range")
	assert_false(orders.customer_names.is_empty(), "spirits have names")
	assert_false(OrderGenerator.orderable_recipes(BOOK).is_empty(), "some recipe has an order price")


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
