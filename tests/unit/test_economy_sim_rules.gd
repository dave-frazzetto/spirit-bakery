extends GutTest
## The economy sim's bakery helpers on in-memory fixtures (tests/support/economy_sim.gd): the best plan never needs
## more than the pantry holds and passes the real BakePlanner, the cafe bot always ends its shift
## with sales it could make, and the bake bot plays by its hands and its seed. No balance numbers.


func _ingredient(id: StringName) -> IngredientData:
	var i := IngredientData.new()
	i.id = id
	return i


func _recipe(id: StringName, price: int, parts: Array) -> RecipeData:
	var r := RecipeData.new()
	r.id = id
	r.walk_in_price = price
	r.demand_weight = 1.0
	for p: Array in parts:
		var a := IngredientAmount.new()
		a.ingredient = p[0]
		a.amount = p[1]
		r.ingredients.append(a)
	return r


func _fixture() -> Dictionary:
	var wheat: IngredientData = _ingredient(&"wheat")
	var sugar: IngredientData = _ingredient(&"cobweb_sugar")
	var goo: IngredientData = _ingredient(&"goo")
	var recipes: Array[RecipeData] = [
		_recipe(&"bun", 2, [[wheat, 2], [goo, 1]]),
		_recipe(&"cake", 9, [[wheat, 1], [sugar, 2], [goo, 3]]),
		_recipe(&"tart", 5, [[sugar, 1], [goo, 2]]),
		_recipe(&"puff", 4, [[wheat, 1], [goo, 1]]),
	]
	return {"recipes": recipes}


func test_best_plans_fit_the_pantry_and_the_real_planner() -> void:
	var recipes: Array[RecipeData] = _fixture()["recipes"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i: int in 60:
		var pantry: Dictionary[StringName, int] = {&"wheat": rng.randi_range(0, 12), &"cobweb_sugar": rng.randi_range(0, 9),
				&"goo": rng.randi_range(0, 15)}
		var slots: int = rng.randi_range(1, 4)
		var demand: int = rng.randi_range(1, 14)
		var plan: ShiftPlan = EconomySim.best_plan(recipes, pantry, slots, demand)
		var reserved: Dictionary[StringName, int] = plan.reserved_ingredients()
		for id: StringName in reserved:
			assert_lte(reserved[id], pantry.get(id, 0), "plan %d never needs more %s than the pantry holds" % [i, id])
		var filled: int = 0
		for slot: PlanSlot in plan.slots:
			if slot != null and not slot.is_empty():
				filled += 1
		assert_lte(filled, slots, "never more recipes than slots")
		assert_true(EconomySim.plan_is_legal(plan, recipes, pantry, slots), "the real BakePlanner accepts plan %d" % i)


func test_the_cafe_bot_ends_the_shift_and_sells_only_its_stock() -> void:
	var recipes: Array[RecipeData] = _fixture()["recipes"]
	var book := RecipeBook.new()
	book.recipes = recipes
	var settings := BakerySettings.new()
	for profile: EconomySim.Profile in EconomySim.profiles():
		var stock: Dictionary[StringName, int] = {&"bun": 3, &"cake": 2}
		var jinxed: Dictionary[StringName, int] = {&"tart": 2}
		var session := CafeSession.new(settings, book, 50, stock, 6, 11, [], jinxed)
		var result: Dictionary = EconomySim.play_cafe(session, profile, 11)
		assert_true(session.is_ended(), "%s: the shift ends" % profile.name)
		assert_lte(int(result["served"]) + int(result["counter_sold"]), 7, "never more pastries sold than stocked")
		assert_gt(int(result["counter_sold"]) + int(result["counter_unsold"]), 0, "guests without a chair came to the counter")
		assert_gte(int(result["obols"]), 0)


## A wide, slowly sinking bake.
func _lazy_bake() -> CauldronBakeData:
	var b: CauldronBakeData = NightShiftKit.bake()
	b.heat_zone_start = 30.0
	b.heat_zone_end = 85.0
	b.heat_jinx_start = 85.0
	b.heat_fall_per_sec = 8.0
	b.stir_zone_start = 30.0
	b.stir_zone_end = 85.0
	b.stir_jinx_start = 85.0
	b.stir_fall_per_sec = 8.0
	return b


## A sliver of a zone, sinking fast.
func _twitchy_bake() -> CauldronBakeData:
	var b: CauldronBakeData = NightShiftKit.bake()
	b.heat_zone_start = 68.0
	b.heat_zone_end = 80.0
	b.heat_fall_per_sec = 24.0
	b.stir_zone_start = 68.0
	b.stir_zone_end = 80.0
	b.stir_fall_per_sec = 18.0
	return b


func _skill(reaction: float, jitter: float, stir_error: float, spread: float) -> BakeBot.Skill:
	var s := BakeBot.Skill.new()
	s.reaction = reaction
	s.press_jitter = jitter
	s.stir_error = stir_error
	s.aim = 0.5
	s.aim_spread = spread
	return s


func _jinxes(bake: CauldronBakeData, skill: BakeBot.Skill, tries: int) -> int:
	var count: int = 0
	for i: int in tries:
		if BakeBot.play(bake, NightShiftKit.settings(), skill, i)["jinxed"]:
			count += 1
	return count


func test_a_perfect_bake_bot_bakes_a_lazy_bake() -> void:
	var perfect: BakeBot.Skill = _skill(0.0, 0.0, 0.0, 0.0)
	for i: int in 5:
		var one: Dictionary = BakeBot.play(_lazy_bake(), NightShiftKit.settings(), perfect, i)
		assert_false(one["jinxed"], "seed %d is not jinxed" % i)
		assert_false(one["capped"], "seed %d fills the ring" % i)
		assert_gte(float(one["seconds"]), _lazy_bake().charge_seconds, "no faster than the ring fills")


func test_a_near_perfect_bake_bot_bakes_a_lazy_bake_and_hardly_ever_jinxes_a_twitchy_one() -> void:
	var near_perfect: BakeBot.Skill = _skill(0.1, 0.02, 0.05, 1.0)
	assert_eq(_jinxes(_lazy_bake(), near_perfect, 40), 0, "a lazy bake is never jinxed")
	var clumsy: BakeBot.Skill = _skill(0.45, 0.2, 0.4, 8.0)
	assert_lt(_jinxes(_twitchy_bake(), near_perfect, 40), _jinxes(_twitchy_bake(), clumsy, 40), "better hands, fewer jinxes")


func test_the_bake_bot_never_moves_faster_than_its_hands() -> void:
	var clumsy: BakeBot.Skill = _skill(0.45, 0.2, 0.4, 8.0)
	clumsy.max_presses_per_sec = 3.0
	clumsy.max_turns_per_sec = 2.0
	for i: int in 10:
		var one: Dictionary = BakeBot.play(_twitchy_bake(), NightShiftKit.settings(), clumsy, i)
		assert_lte(int(one["presses"]), ceili(float(one["seconds"]) * 3.0), "seed %d presses" % i)
		assert_lte(float(one["turns"]), float(one["seconds"]) * 2.0 + 0.001, "seed %d turns" % i)


func test_a_bake_nobody_can_hold_is_cut_off_and_not_jinxed() -> void:
	var sinking: CauldronBakeData = _lazy_bake()
	sinking.stir_fall_per_sec = sinking.stir_per_turn * 10.0
	var one: Dictionary = BakeBot.play(sinking, NightShiftKit.settings(), _skill(0.0, 0.0, 0.0, 0.0), 1)
	assert_true(one["capped"])
	assert_false(one["jinxed"])
	assert_eq(float(one["seconds"]), BakeBot.CAP_SECONDS)


func test_a_clumsy_bake_bot_jinxes_a_twitchy_bake_more_than_a_lazy_one() -> void:
	var clumsy: BakeBot.Skill = _skill(0.45, 0.2, 0.4, 8.0)
	assert_gt(_jinxes(_twitchy_bake(), clumsy, 40), _jinxes(_lazy_bake(), clumsy, 40))


func test_the_bake_bot_plays_the_same_bake_for_the_same_seed() -> void:
	var lengths: Dictionary[float, bool] = {}
	var clumsy: BakeBot.Skill = _skill(0.45, 0.2, 0.4, 8.0)
	for i: int in 5:
		assert_eq(BakeBot.play(_twitchy_bake(), NightShiftKit.settings(), clumsy, i),
				BakeBot.play(_twitchy_bake(), NightShiftKit.settings(), clumsy, i), "seed %d" % i)
		lengths[float(BakeBot.play(_twitchy_bake(), NightShiftKit.settings(), clumsy, i)["seconds"])] = true
	assert_gt(lengths.size(), 1, "other seeds, other bakes")


func test_the_haul_holds_the_supply_and_the_drops_of_won_fights_only() -> void:
	var data := EconomySim.Data.new()
	data.drops = IngredientDropSettings.new()
	data.book = RecipeBook.new()
	data.book.recipes = [_recipe(&"bun", 2, [[_ingredient(&"wheat"), 1]])] as Array[RecipeData]
	var run: Dictionary = {
		"nodes": [{"id": "a", "level": 1, "spots": [], "supply": true, "cleared": true}],
		"fights": [{"won": true, "drops": {"wheat": 2, "milk": 1}}, {"won": true}, {"won": false, "drops": {"eyes": 1}}],
	}
	assert_eq(EconomySim.haul_of(run, 1, data), {&"wheat": RecipeSupply.ROUND_TO + 2, &"milk": 1} as Dictionary[StringName, int])
