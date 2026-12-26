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


## A bake with round numbers: both zones 40..80, one press or turn adds 10, both sink 10 per second, the ring takes 2 s.
static func bake() -> CauldronBakeData:
	var b := CauldronBakeData.new()
	b.heat_zone_start = 40.0
	b.heat_zone_end = 80.0
	b.heat_jinx_start = 80.0
	b.heat_per_press = 10.0
	b.heat_fall_per_sec = 10.0
	b.stir_zone_start = 40.0
	b.stir_zone_end = 80.0
	b.stir_jinx_start = 80.0
	b.stir_per_turn = 10.0
	b.stir_fall_per_sec = 10.0
	b.charge_seconds = 2.0
	return b


## Pastry Time settings with explicit bake numbers.
static func settings() -> PastryTimeSettings:
	var s := PastryTimeSettings.new()
	s.charge_drain_factor = 0.5
	s.jinx_grace_sec = 1.0
	s.jinx_clear_factor = 2.0
	return s


## Outcomes (true = jinxed) as the typed array a [ShiftResult] takes.
static func jinxed(values: Array) -> Array[bool]:
	var out: Array[bool] = []
	for v: Variant in values:
		out.append(bool(v))
	return out
