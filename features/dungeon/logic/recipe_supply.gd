class_name RecipeSupply
extends RefCounted
## What the first room must hold so one visit always bakes something: the cheapest recipe of the spell book, split over
## several gathering spots, except its fight-only ingredient (Substance), which the room's guard drops
## ([method units_of]). Computed from the live [RecipeBook], so it follows every change to the recipes. Node-free.


## The recipe that takes the fewest ingredients among those that fit a night of [param night_slots] (a tie: the lower
## price, then the book's order). Null when the book has no recipe that can be baked from ingredients.
static func cheapest(book: RecipeBook, night_slots: int) -> RecipeData:
	var best: RecipeData = null
	if book == null:
		return best
	for recipe: RecipeData in book.recipes:
		if recipe == null or recipe.slot_cost > night_slots:
			continue
		var cost: int = ingredient_count(recipe)
		if cost <= 0:
			continue
		var best_cost: int = ingredient_count(best)
		if best == null or cost < best_cost or (cost == best_cost and recipe.walk_in_price < best.walk_in_price):
			best = recipe
	return best


## How many ingredients one batch of [param recipe] takes in total.
static func ingredient_count(recipe: RecipeData) -> int:
	return _units(recipe).size()


## How many units of [param ingredient] one batch of [param recipe] takes (matched by id).
static func units_of(recipe: RecipeData, ingredient: IngredientData) -> int:
	var count: int = 0
	if ingredient == null:
		return count
	for unit: IngredientData in _units(recipe):
		if unit.id == ingredient.id:
			count += 1
	return count


## Splits everything one batch of [param recipe] takes, but [param skip] (the fight-only Substance, matched by id), into
## one yield list per spot: one ingredient kind per spot (in the recipe's order), its amount rounded up to a multiple of
## [constant GatherSpotState.PRESSES] (a spot takes three presses of a third each; ADR
## gathering-spots-take-three-presses-each-giving-a-third). Never more than [param max_spots] spots: with fewer places
## than kinds, the last spot also holds the kinds left over, so nothing is ever left out.
static func split(recipe: RecipeData, max_spots: int, skip: IngredientData = null) -> Array[Array]:
	var spots: Array[Array] = []
	if max_spots <= 0:
		return spots
	var kinds: Array[IngredientAmount] = []
	for part: IngredientAmount in _bundle(_units(recipe)):
		if skip != null and part.ingredient.id == skip.id:
			continue
		var merged: bool = false
		for kind: IngredientAmount in kinds:
			if kind.ingredient.id == part.ingredient.id:
				kind.amount += part.amount
				merged = true
				break
		if not merged:
			kinds.append(part)
	for kind: IngredientAmount in kinds:
		kind.amount = GatherSpotState.round_up_to_sets(kind.amount)
		if spots.size() < max_spots:
			var parts: Array[IngredientAmount] = [kind]
			spots.append(parts)
		else:
			spots[-1].append(kind)
	return spots


## One entry per single ingredient, equal ones next to each other.
static func _units(recipe: RecipeData) -> Array[IngredientData]:
	var units: Array[IngredientData] = []
	if recipe == null:
		return units
	for part: IngredientAmount in recipe.ingredients:
		if part != null and part.ingredient != null:
			for i: int in part.amount:
				units.append(part.ingredient)
	return units


static func _bundle(units: Array[IngredientData]) -> Array[IngredientAmount]:
	var parts: Array[IngredientAmount] = []
	for ingredient: IngredientData in units:
		if parts.is_empty() or parts[-1].ingredient != ingredient:
			var part := IngredientAmount.new()
			part.ingredient = ingredient
			part.amount = 0
			parts.append(part)
		parts[-1].amount += 1
	return parts
