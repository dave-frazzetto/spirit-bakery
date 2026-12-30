class_name RecipeSupply
extends RefCounted
## What the first room must hold so one visit always bakes something: the cheapest recipe of the spell book, split over
## several gathering spots, except its fight-only ingredient (Substance), which the room's guard drops
## ([method units_of]). Computed from the live [RecipeBook], so it follows every change to the recipes. Node-free.

## The first room gives each kind in multiples of this: a little more than one pastry takes.
const ROUND_TO := 3


## The recipe whose one pastry takes the fewest ingredients (a tie: the lower price, then the book's order). Null when
## the book has no recipe that can be baked from ingredients.
static func cheapest(book: RecipeBook) -> RecipeData:
	var best: RecipeData = null
	if book == null:
		return best
	for recipe: RecipeData in book.recipes:
		if recipe == null:
			continue
		var cost: int = ingredient_count(recipe)
		if cost <= 0:
			continue
		var best_cost: int = ingredient_count(best)
		if best == null or cost < best_cost or (cost == best_cost and recipe.walk_in_price < best.walk_in_price):
			best = recipe
	return best


## How many ingredients one pastry of [param recipe] takes in total.
static func ingredient_count(recipe: RecipeData) -> int:
	return _units(recipe).size()


## How many units of [param ingredient] one pastry of [param recipe] takes (matched by id).
static func units_of(recipe: RecipeData, ingredient: IngredientData) -> int:
	var count: int = 0
	if ingredient == null:
		return count
	for unit: IngredientData in _units(recipe):
		if unit.id == ingredient.id:
			count += 1
	return count


## Splits everything one pastry of [param recipe] takes, but [param skip] (the fight-only Substance, matched by id), into
## one yield list per spot (a press gives one unit; ADR
## one-press-gives-one-ingredient-and-a-room-s-spots-share-its-total): one ingredient kind per spot, in the recipe's order,
## each kind's amount rounded up to a multiple of [constant ROUND_TO] and spread over as many spots as it takes to hold at
## most [param units_per_spot] each. Never more than [param max_spots] spots, and nothing is ever left out: with too few
## places the spots hold more, and with fewer places than kinds the last spot also holds the kinds left over.
static func split(recipe: RecipeData, max_spots: int, skip: IngredientData = null, units_per_spot: int = ROUND_TO) -> Array[Array]:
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
	# Spots per kind: one each, then the places left go one by one to the kind whose spots hold the most.
	var shares: Array[int] = []
	for kind: IngredientAmount in kinds:
		kind.amount = ceili(kind.amount / float(ROUND_TO)) * ROUND_TO
		shares.append(1)
	for place: int in maxi(max_spots - kinds.size(), 0):
		var fullest: int = -1
		for k: int in kinds.size():
			var held: float = kinds[k].amount / float(shares[k])
			if held > units_per_spot and (fullest < 0 or held > kinds[fullest].amount / float(shares[fullest])):
				fullest = k
		if fullest < 0:
			break
		shares[fullest] += 1
	for k: int in kinds.size():
		if spots.size() >= max_spots:
			spots[-1].append(kinds[k])
			continue
		for n: int in shares[k]:
			var part := IngredientAmount.new()
			part.ingredient = kinds[k].ingredient
			@warning_ignore("integer_division")
			part.amount = kinds[k].amount * (n + 1) / shares[k] - kinds[k].amount * n / shares[k]
			var parts: Array[IngredientAmount] = [part]
			spots.append(parts)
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
