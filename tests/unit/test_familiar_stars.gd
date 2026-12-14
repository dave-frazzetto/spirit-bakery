extends GutTest
## Familiar star charts (PRD familiar-constellations, ADR familiar-stars-cost-obols): StarChart lighting
## rules (paid in Obols, or in the chart's currency ingredient when it sets one), FamiliarModifiers sums, the sacrifice unlock, the run's max HP bonus
## and heal after a won fight, and data invariants of every chart. Rules use an in-memory roster injected
## through FamiliarModifiers.roster_override; the data test derives everything from the data.

const ROSTER_PATH := "res://data/familiars/familiar_roster.tres"
const FAM := &"fam"
const COIN := &"test_currency"

var _roster: FamiliarRoster
var _chart: StarChartData


func _star(id: StringName, cost: int, requires: Array[StringName] = [], constellation: StringName = &"shown") -> StarData:
	var s := StarData.new()
	s.id = id
	s.cost = cost
	s.requires = requires
	s.constellation = constellation
	return s


func _constellation(id: StringName, revealed: bool) -> ConstellationData:
	var c := ConstellationData.new()
	c.id = id
	c.revealed = revealed
	return c


func before_each() -> void:
	var root := _star(&"root", 10, [] as Array[StringName], &"")
	root.max_health_bonus = 5
	root.unlocks_sacrifice = true
	var a := _star(&"a", 20, [&"root"] as Array[StringName])
	a.heal_after_won_fight = 2
	var b := _star(&"b", 30, [&"a"] as Array[StringName])
	b.sequence_damage_min_length = 3
	b.sequence_damage_multiplier = 1.25
	var c := _star(&"c", 40, [&"root"] as Array[StringName])
	c.sequence_damage_min_length = 5
	c.sequence_damage_multiplier = 1.5
	c.start_block = 3
	var hidden := _star(&"hidden", 1, [&"root"] as Array[StringName], &"veiled")
	hidden.max_health_bonus = 100
	_chart = StarChartData.new()
	_chart.root_star = &"root"
	_chart.constellations = [_constellation(&"shown", true), _constellation(&"veiled", false)] as Array[ConstellationData]
	_chart.stars = [root, a, b, c, hidden] as Array[StarData]
	var familiar := FamiliarData.new()
	familiar.id = FAM
	familiar.revealed = true
	familiar.star_chart = _chart
	_roster = FamiliarRoster.new()
	_roster.familiars = [familiar] as Array[FamiliarData]
	FamiliarModifiers.roster_override = _roster
	GameState.start_new_game()


func after_each() -> void:
	FamiliarModifiers.reset_overrides()
	GameState.start_new_game()


func test_a_star_needs_its_requirements_lit() -> void:
	var none: Array[StringName] = []
	assert_eq(StarChart.check(_chart, none, &"root", 999), StarChart.Verdict.OK, "the root has no requirement")
	assert_eq(StarChart.check(_chart, none, &"a", 999), StarChart.Verdict.LOCKED)
	assert_eq(StarChart.check(_chart, [&"root"] as Array[StringName], &"a", 999), StarChart.Verdict.OK)
	assert_eq(StarChart.check(_chart, [&"root"] as Array[StringName], &"b", 999), StarChart.Verdict.LOCKED,
			"connected only through a lit star")


func test_currency_revealed_constellation_and_no_double_light() -> void:
	var lit: Array[StringName] = [&"root"]
	assert_eq(StarChart.check(_chart, lit, &"a", 19), StarChart.Verdict.TOO_POOR)
	assert_eq(StarChart.check(_chart, lit, &"hidden", 999), StarChart.Verdict.HIDDEN)
	assert_eq(StarChart.check(_chart, lit, &"root", 999), StarChart.Verdict.LIT)
	assert_eq(StarChart.check(_chart, lit, &"nope", 999), StarChart.Verdict.UNKNOWN)


func _use_ingredient_currency() -> void:
	var currency := IngredientData.new()
	currency.id = COIN
	_chart.currency = currency


func test_light_spends_obols_by_default_and_emits() -> void:
	GameState.obols = 25
	GameState.add_ingredient(COIN, 99)
	watch_signals(EventBus)
	assert_true(StarChart.light(FAM, &"root"))
	assert_eq(GameState.obols, 15, "the cost is paid at once, in Obols")
	assert_eq(GameState.get_ingredient_count(COIN), 99, "ingredients are not spent")
	assert_eq(StarChart.lit_stars(FAM), [&"root"] as Array[StringName])
	assert_signal_emitted_with_parameters(EventBus, "familiar_stars_changed", [FAM])
	assert_false(StarChart.light(FAM, &"root"), "no double light")
	assert_false(StarChart.light(FAM, &"a"), "too poor")
	assert_eq(GameState.obols, 15, "a refused light costs nothing")
	assert_eq(StarChart.held(_chart), 15)


func test_light_spends_the_currency_ingredient_when_the_chart_sets_one() -> void:
	_use_ingredient_currency()
	GameState.obols = 999
	GameState.add_ingredient(COIN, 25)
	assert_true(StarChart.light(FAM, &"root"))
	assert_eq(GameState.get_ingredient_count(COIN), 15)
	assert_eq(GameState.obols, 999, "Obols are not spent on an ingredient chart")
	assert_false(StarChart.light(FAM, &"a"), "too poor")


func test_light_never_spends_the_reserved_amount() -> void:
	_use_ingredient_currency()
	GameState.add_ingredient(COIN, 12)
	assert_eq(StarChart.can_light(FAM, &"root", 3), StarChart.Verdict.TOO_POOR, "12 held, 3 set aside: 9 < 10")
	assert_false(StarChart.light(FAM, &"root", 3))
	assert_eq(GameState.get_ingredient_count(COIN), 12, "nothing spent")
	assert_true(StarChart.light(FAM, &"root", 2))
	assert_eq(GameState.get_ingredient_count(COIN), 2, "the reserved amount is left")


func test_grant_ignores_requirements_and_cost_but_not_hidden() -> void:
	GameState.obols = 7
	assert_true(StarChart.grant(FAM, &"b"))
	assert_eq(GameState.obols, 7)
	assert_false(StarChart.grant(FAM, &"hidden"), "hidden constellation")
	assert_false(StarChart.grant(FAM, &"b"), "already lit")


func test_unlight_and_reset_refund_nothing() -> void:
	GameState.obols = 100
	StarChart.light(FAM, &"root")
	StarChart.light(FAM, &"a")
	assert_true(StarChart.unlight(FAM, &"root"))
	assert_eq(StarChart.lit_stars(FAM), [&"a"] as Array[StringName], "stars that need it stay lit")
	assert_false(StarChart.unlight(FAM, &"root"))
	StarChart.reset(FAM)
	assert_eq(StarChart.lit_stars(FAM).size(), 0)
	assert_eq(GameState.obols, 70, "no refund")


func test_counts_cover_the_root_and_revealed_constellations() -> void:
	assert_eq(StarChart.total_count(FAM), 4)
	StarChart.grant(FAM, &"root")
	StarChart.grant(FAM, &"c")
	assert_eq(StarChart.lit_count(FAM), 2)


func test_new_game_clears_the_stars() -> void:
	StarChart.grant(FAM, &"root")
	GameState.start_new_game()
	assert_eq(StarChart.lit_stars(FAM).size(), 0)
	assert_true(GameState.familiar_stars.is_empty())


func test_modifiers_sum_lit_stars_and_keep_only_the_best_multiplier() -> void:
	var lit: Dictionary = {FAM: [&"root", &"a", &"b", &"c", &"root", &"nope", &"hidden"]}
	var mods: FamiliarModifiers = FamiliarModifiers.from_lit(_roster, lit)
	assert_eq(mods.max_health_bonus, 5, "a star listed twice counts once; a hidden star counts not at all")
	assert_eq(mods.heal_after_won_fight, 2)
	assert_eq(mods.start_block, 3)
	assert_eq(mods.sequence_multiplier(2), 1.0)
	assert_eq(mods.sequence_multiplier(3), 1.25)
	assert_eq(mods.sequence_multiplier(6), 1.5, "the highest applicable multiplier, never 1.25 x 1.5")
	assert_true(mods.sacrifice_unlocked)
	assert_eq(FamiliarModifiers.from_lit(_roster, {}).max_health_bonus, 0)
	assert_false(FamiliarModifiers.from_lit(_roster, {}).sacrifice_unlocked)


func test_current_reads_game_state() -> void:
	StarChart.grant(FAM, &"root")
	assert_eq(FamiliarModifiers.current().max_health_bonus, 5)
	assert_false(FamiliarModifiers.from_lit(_roster, {}).to_witch_passives().sacrifice_unlocked,
			"no star lit: sacrificing is locked in dungeon fights")
	var passives: WitchPassives = FamiliarModifiers.current().to_witch_passives()
	assert_true(passives.sacrifice_unlocked, "the root unlocks sacrificing")
	assert_eq(passives.start_block, 0)


func test_run_adds_the_max_hp_bonus_and_heals_after_won_fights() -> void:
	var mods: FamiliarModifiers = FamiliarModifiers.from_lit(_roster, {FAM: [&"root", &"a"]})
	var run: RunState = RunState.start(null, [] as Array[CardData], 30, 1, mods)
	assert_eq(run.max_health, 35)
	assert_eq(run.health, 35, "a run starts at full health")
	run.set_health_from_combat(34)
	assert_eq(run.heal_after_won_fight(), 1, "capped at max health")
	assert_eq(run.health, 35)
	var plain: RunState = RunState.start(null, [] as Array[CardData], 30, 1)
	assert_eq(plain.max_health, 30)
	assert_eq(plain.heal_after_won_fight(), 0)
	assert_not_null(plain.witch_passives(), "no stars (the prologue): empty passives, never null")
	assert_false(plain.witch_passives().sacrifice_unlocked, "so sacrificing stays locked")


func test_every_star_chart_is_well_formed() -> void:
	var roster: FamiliarRoster = load(ROSTER_PATH) as FamiliarRoster
	assert_not_null(roster)
	if roster == null:
		return
	var charts: int = 0
	for familiar: FamiliarData in roster.familiars:
		if familiar == null or familiar.star_chart == null:
			continue
		charts += 1
		var chart: StarChartData = familiar.star_chart
		var where: String = String(familiar.id)
		var root: StarData = chart.find_star(chart.root_star)
		assert_not_null(root, "%s: the root star exists" % where)
		if root != null:
			assert_true(root.requires.is_empty(), "%s: the root needs nothing" % where)
		var constellation_ids: Dictionary[StringName, bool] = {}
		for constellation: ConstellationData in chart.constellations:
			assert_not_null(constellation, "%s: no empty constellation slot" % where)
			if constellation != null:
				assert_false(constellation_ids.has(constellation.id), "%s: unique constellation %s" % [where, constellation.id])
				constellation_ids[constellation.id] = true
		var ids: Dictionary[StringName, bool] = {}
		for star: StarData in chart.stars:
			assert_not_null(star, "%s: no empty star slot" % where)
			if star == null:
				continue
			assert_ne(star.id, &"", "%s: star has an id" % where)
			assert_false(ids.has(star.id), "%s: unique star %s" % [where, star.id])
			ids[star.id] = true
			assert_true(star.cost >= 0, "%s: %s has a cost" % [where, star.id])
			if star.id != chart.root_star:
				assert_true(constellation_ids.has(star.constellation), "%s: %s's constellation exists" % [where, star.id])
				assert_false(star.requires.is_empty(), "%s: %s connects to the chart" % [where, star.id])
		for star: StarData in chart.stars:
			if star == null:
				continue
			for required: StringName in star.requires:
				assert_true(ids.has(required), "%s: %s requires an existing star (%s)" % [where, star.id, required])
	assert_true(charts > 0, "some familiar has a star chart")
