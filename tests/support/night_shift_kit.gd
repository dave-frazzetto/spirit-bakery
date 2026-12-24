class_name NightShiftKit
extends RefCounted
## In-memory fixtures for the night shift rules tests (never reads data/).


## A recipe: [param needs] maps ingredient id to amount.
## [param needs] is what ONE pastry takes.
static func recipe(id: StringName, needs: Dictionary, price: int = 2) -> RecipeData:
	var r := RecipeData.new()
	r.id = id
	r.walk_in_price = price
	for ingredient_id: StringName in needs:
		var ingredient := IngredientData.new()
		ingredient.id = ingredient_id
		var amount := IngredientAmount.new()
		amount.ingredient = ingredient
		amount.amount = needs[ingredient_id]
		r.ingredients.append(amount)
	return r


## A plan from (recipe, count) pairs: [[bun, 3], [cake, 1]].
static func plan(pairs: Array) -> ShiftPlan:
	var slots: Array[PlanSlot] = []
	for pair: Array in pairs:
		slots.append(PlanSlot.new(pair[0] as RecipeData, int(pair[1])))
	return ShiftPlan.new(slots)


## Pastry Time settings with explicit bonus fractions.
static func settings(good: float = 0.25, perfect: float = 0.5) -> PastryTimeSettings:
	var s := PastryTimeSettings.new()
	s.good_bonus = good
	s.perfect_bonus = perfect
	s.max_sweeps = 3
	return s


## A steady bar: Perfect centred on [param sweet], [param sweep] seconds per sweep.
static func bar(sweet: float = 0.5, perfect: float = 0.1, good: float = 0.1, jinx: float = 0.1,
		sweep: float = 1.0) -> TimingBarData:
	var b := TimingBarData.new()
	b.sweet_spot = sweet
	b.perfect_width = perfect
	b.good_width = good
	b.jinx_width = jinx
	b.sweep_seconds = sweep
	b.motion = TimingBarData.Motion.STEADY
	return b


## Zones as the typed array a [ShiftResult] takes.
static func zones(values: Array) -> Array[int]:
	var out: Array[int] = []
	for v: Variant in values:
		out.append(int(v))
	return out
