class_name NightShift
extends RefCounted
## Applies a finished night shift to GameState (Night Shift SDD 11.8b, 14.4,
## 16.4): computes the yield lines, consumes the plan's ingredients once, adds
## the pastries (a jinxed slot's into [member GameState.jinxed_goods], its own stack), spoils every remaining ingredient into the compost bin, locks
## the table for the rest of the day, clears the pending plan and makes today's shop
## session available (DayCycle.open_shop, PRD cafe-and-popularity FR-12; no customer is resolved here). Bakery upgrades (BakeryModifiers) add
## pastries per recipe slot and can keep ingredients from spoiling.
## Applying the same result twice does nothing the second time.


const DEFAULT_BOOK: RecipeBook = preload("res://data/recipe_book.tres")


## [param book] lists the ingredients; those with [member IngredientData.spoils] false stay in the pantry.
static func apply(result: ShiftResult, settings: PastryTimeSettings, book: RecipeBook = DEFAULT_BOOK) -> void:
	if result == null or result.applied:
		return
	result.applied = true
	var mods: BakeryModifiers = BakeryModifiers.current()
	result.lines = YieldCalculator.calculate(result.plan, result.zones, settings, mods.extra_pastries_per_slot)
	var reserved: Dictionary[StringName, int] = result.plan.reserved_ingredients()
	if not GameState.remove_ingredients(reserved):
		# Should not happen (the plan was checked); consume what is there.
		for id: StringName in reserved:
			GameState.remove_ingredient(id, mini(reserved[id], GameState.get_ingredient_count(id)))
	for line: YieldLine in result.lines:
		if line.total() <= 0:
			continue
		if line.is_jinxed():
			GameState.add_jinxed_good(line.recipe.id, line.total())
		else:
			GameState.add_crafted_good(line.recipe.id, line.total())
	if mods.ingredients_never_spoil:
		result.spoiled = {}
	else:
		var keep: Array[StringName] = []
		for ingredient: IngredientData in (book.ingredients if book != null else [] as Array[IngredientData]):
			if ingredient != null and not ingredient.spoils:
				keep.append(ingredient.id)
		result.spoiled = GameState.spoil_all_ingredients(keep)
	GameState.shift_locked = true
	GameState.pending_shift = null
	DayCycle.open_shop()
