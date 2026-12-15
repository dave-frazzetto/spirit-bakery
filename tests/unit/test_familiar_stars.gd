extends GutTest
## Familiar star charts (PRD familiar-constellations, ADR familiar-stars-are-a-capped-point-currency-bought-with-obols):
## the star currency (linear price, cap of a fraction of the chart's ranks), spending a star to light or rank up,
## requirements, the free respec, FamiliarModifiers per rank, the run's max HP bonus and heal after a won fight, and
## data invariants of every chart. Rules use an in-memory roster injected through FamiliarModifiers.roster_override;
## the data test derives everything from the data.

const ROSTER_PATH := "res://data/familiars/familiar_roster.tres"
const FAM := &"fam"

var _roster: FamiliarRoster
var _chart: StarChartData


func _star(id: StringName, max_rank: int, requires: Array[StringName] = [], constellation: StringName = &"shown") -> StarData:
	var s := StarData.new()
	s.id = id
	s.max_rank = max_rank
	s.requires = requires
	s.constellation = constellation
	return s


func _constellation(id: StringName, revealed: bool) -> ConstellationData:
	var c := ConstellationData.new()
	c.id = id
	c.revealed = revealed
	return c


func before_each() -> void:
	var root := _star(&"root", 1, [] as Array[StringName], &"")
	root.max_health_bonus = 5
	root.unlocks_sacrifice = true
	var a := _star(&"a", 3, [&"root"] as Array[StringName])
	a.heal_after_won_fight = 2
	var b := _star(&"b", 3, [&"a"] as Array[StringName])
	b.start_block = 1
	var c := _star(&"c", 2, [&"root"] as Array[StringName])
	c.max_health_bonus = 10
	var hidden := _star(&"hidden", 3, [&"root"] as Array[StringName], &"veiled")
	hidden.max_health_bonus = 100
	_chart = StarChartData.new()
	_chart.root_star = &"root"
	_chart.star_base_price = 10
	_chart.star_price_step = 5
	_chart.cap_fraction = 0.6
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


func _ranks(d: Dictionary) -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {}
	out.assign(d)
	return out


#region The star currency
func test_price_is_linear_in_stars_bought_and_cap_is_a_fraction_of_the_ranks() -> void:
	assert_eq(_chart.total_ranks(), 9, "1 + 3 + 3 + 2; the hidden constellation does not count")
	assert_eq(_chart.star_cap(), 5, "floor(0.6 x 9)")
	assert_eq(_chart.star_price(0), 10)
	assert_eq(_chart.star_price(1), 15)
	assert_eq(_chart.star_price(4), 30)
	_chart.cap_fraction = 1.0
	assert_eq(_chart.star_cap(), 9)


func test_buy_pays_the_next_price_and_stops_at_the_cap() -> void:
	GameState.obols = 1000
	watch_signals(EventBus)
	assert_true(StarChart.buy(FAM))
	assert_eq(GameState.obols, 990)
	assert_signal_emitted_with_parameters(EventBus, "familiar_stars_changed", [FAM])
	assert_true(StarChart.buy(FAM))
	assert_eq(GameState.obols, 975, "the second star costs base + step")
	assert_eq(StarChart.next_price(FAM), 20)
	for i: int in 3:
		assert_true(StarChart.buy(FAM))
	assert_eq(StarChart.bought(FAM), 5)
	assert_true(StarChart.at_cap(FAM))
	var before: int = GameState.obols
	assert_false(StarChart.buy(FAM), "no sixth star")
	assert_eq(GameState.obols, before)


func test_buy_needs_the_obols() -> void:
	GameState.obols = 9
	assert_false(StarChart.can_buy(FAM))
	assert_false(StarChart.buy(FAM))
	assert_eq(GameState.obols, 9, "a refused buy costs nothing")
	assert_eq(StarChart.bought(FAM), 0)
	GameState.obols = 10
	assert_true(StarChart.buy(FAM))
	assert_eq(GameState.obols, 0)
#endregion


#region Spending
func test_a_star_needs_its_requirements_lit_and_an_unspent_star() -> void:
	var none: Dictionary[StringName, int] = {}
	assert_eq(StarChart.check(_chart, none, &"root", 1), StarChart.Verdict.OK, "the root has no requirement")
	assert_eq(StarChart.check(_chart, none, &"root", 0), StarChart.Verdict.NO_STARS)
	assert_eq(StarChart.check(_chart, none, &"a", 9), StarChart.Verdict.LOCKED)
	assert_eq(StarChart.check(_chart, _ranks({&"root": 1}), &"a", 1), StarChart.Verdict.OK)
	assert_eq(StarChart.check(_chart, _ranks({&"root": 1}), &"b", 9), StarChart.Verdict.LOCKED,
			"connected only through a lit star")
	assert_eq(StarChart.check(_chart, _ranks({&"root": 1, &"a": 1}), &"b", 1), StarChart.Verdict.OK,
			"rank 1 of the required star is enough")


func test_verdicts_for_maxed_hidden_and_unknown_stars() -> void:
	var ranks: Dictionary[StringName, int] = _ranks({&"root": 1, &"a": 3})
	assert_eq(StarChart.check(_chart, ranks, &"root", 9), StarChart.Verdict.MAXED)
	assert_eq(StarChart.check(_chart, ranks, &"a", 9), StarChart.Verdict.MAXED)
	assert_eq(StarChart.check(_chart, ranks, &"hidden", 9), StarChart.Verdict.HIDDEN)
	assert_eq(StarChart.check(_chart, ranks, &"nope", 9), StarChart.Verdict.UNKNOWN)


func test_spend_lights_a_star_then_ranks_it_up_to_its_max() -> void:
	GameState.set_stars_bought(FAM, 4)
	assert_true(StarChart.spend(FAM, &"root"))
	assert_true(StarChart.spend(FAM, &"a"))
	assert_eq(StarChart.rank(FAM, &"a"), 1)
	assert_true(StarChart.spend(FAM, &"a"))
	assert_true(StarChart.spend(FAM, &"a"))
	assert_eq(StarChart.rank(FAM, &"a"), 3)
	assert_eq(StarChart.unspent(FAM), 0)
	GameState.set_stars_bought(FAM, 9)
	assert_false(StarChart.spend(FAM, &"a"), "fully ranked")
	assert_false(StarChart.spend(FAM, &"root"), "max rank 1")
	assert_false(StarChart.spend(FAM, &"hidden"))
	assert_eq(StarChart.spent(FAM), 4)
	assert_eq(StarChart.unspent(FAM), 5)


func test_spend_refuses_a_locked_star_or_an_empty_pool() -> void:
	assert_false(StarChart.spend(FAM, &"root"), "nothing bought")
	GameState.set_stars_bought(FAM, 2)
	assert_false(StarChart.spend(FAM, &"a"), "the root is not lit")
	assert_eq(StarChart.spent(FAM), 0)


func test_respec_returns_every_spent_star_and_keeps_the_price() -> void:
	GameState.obols = 1000
	for i: int in 3:
		StarChart.buy(FAM)
	StarChart.spend(FAM, &"root")
	StarChart.spend(FAM, &"a")
	StarChart.spend(FAM, &"a")
	assert_eq(StarChart.unspent(FAM), 0)
	var price: int = StarChart.next_price(FAM)
	var obols: int = GameState.obols
	assert_true(StarChart.respec(FAM))
	assert_eq(StarChart.unspent(FAM), 3, "every spent star is back")
	assert_eq(StarChart.bought(FAM), 3)
	assert_eq(StarChart.next_price(FAM), price, "respec never lowers the price")
	assert_eq(GameState.obols, obols, "free")
	assert_true(GameState.familiar_stars.is_empty())
	assert_false(StarChart.respec(FAM), "nothing to take back")
	assert_eq(StarChart.rank(FAM, &"a"), 0)
	assert_true(StarChart.spend(FAM, &"c") == false, "c needs the root again")
	assert_true(StarChart.spend(FAM, &"root"))


func test_new_game_clears_the_stars_and_the_stars_bought() -> void:
	GameState.set_stars_bought(FAM, 2)
	StarChart.spend(FAM, &"root")
	GameState.start_new_game()
	assert_eq(StarChart.bought(FAM), 0)
	assert_true(GameState.familiar_stars.is_empty())
	assert_true(GameState.familiar_stars_bought.is_empty())


func test_debug_set_rank_buys_what_it_spends_and_reset_forgets_everything() -> void:
	GameState.obols = 7
	assert_true(StarChart.set_rank(FAM, &"b", 3), "requirements and cost ignored")
	assert_eq(GameState.obols, 7)
	assert_eq(StarChart.rank(FAM, &"b"), 3)
	assert_eq(StarChart.bought(FAM), 3, "topped up so no spent star was unbought")
	assert_false(StarChart.set_rank(FAM, &"hidden", 1))
	assert_true(StarChart.set_rank(FAM, &"b", 0))
	assert_eq(StarChart.rank(FAM, &"b"), 0)
	StarChart.grant_star(FAM)
	assert_eq(StarChart.bought(FAM), 4)
	StarChart.reset(FAM)
	assert_eq(StarChart.bought(FAM), 0)


func test_counts_cover_the_root_and_revealed_constellations() -> void:
	assert_eq(StarChart.total_count(FAM), 4)
	StarChart.set_rank(FAM, &"root", 1)
	StarChart.set_rank(FAM, &"c", 2)
	assert_eq(StarChart.lit_count(FAM), 2)
#endregion


#region Modifiers
func test_modifiers_scale_per_rank_and_ignore_hidden_and_unknown_stars() -> void:
	var ranks: Dictionary = {FAM: {&"root": 1, &"a": 2, &"b": 3, &"c": 2, &"nope": 1, &"hidden": 3}}
	var mods: FamiliarModifiers = FamiliarModifiers.from_ranks(_roster, ranks)
	assert_eq(mods.max_health_bonus, 5 + 10 * 2, "per rank: the root once, c twice; a hidden star counts not at all")
	assert_eq(mods.heal_after_won_fight, 2 * 2)
	assert_eq(mods.start_block, 3)
	assert_true(mods.sacrifice_unlocked)
	assert_eq(FamiliarModifiers.from_ranks(_roster, {}).max_health_bonus, 0)
	assert_false(FamiliarModifiers.from_ranks(_roster, {}).sacrifice_unlocked)


func test_a_rank_above_the_max_is_clamped() -> void:
	var mods: FamiliarModifiers = FamiliarModifiers.from_ranks(_roster, {FAM: {&"c": 9}})
	assert_eq(mods.max_health_bonus, 20, "max rank 2")


func test_current_reads_game_state() -> void:
	StarChart.set_rank(FAM, &"root", 1)
	assert_eq(FamiliarModifiers.current().max_health_bonus, 5)
	assert_false(FamiliarModifiers.from_ranks(_roster, {}).to_witch_passives().sacrifice_unlocked,
			"no star lit: sacrificing is locked in dungeon fights")
	StarChart.set_rank(FAM, &"b", 2)
	var passives: WitchPassives = FamiliarModifiers.current().to_witch_passives()
	assert_true(passives.sacrifice_unlocked, "the root unlocks sacrificing")
	assert_eq(passives.start_block, 2)


func test_effect_text_names_the_value_of_the_rank() -> void:
	var a: StarData = _chart.find_star(&"a")
	assert_eq(a.effect_text(1), "Heal 2 HP after each won fight")
	assert_eq(a.effect_text(3), "Heal 6 HP after each won fight")
	assert_eq(a.effect_text(0), a.effect_text(1), "rank 0 reads what lighting it gives")


func test_run_adds_the_max_hp_bonus_and_heals_after_won_fights() -> void:
	var mods: FamiliarModifiers = FamiliarModifiers.from_ranks(_roster, {FAM: {&"root": 1, &"a": 2}})
	var run: RunState = RunState.start(null, [] as Array[CardData], 30, 1, mods)
	assert_eq(run.max_health, 35)
	assert_eq(run.health, 35, "a run starts at full health")
	run.set_health_from_combat(30)
	assert_eq(run.heal_after_won_fight(), 4, "two ranks of 2 HP")
	assert_eq(run.health, 34)
	var plain: RunState = RunState.start(null, [] as Array[CardData], 30, 1)
	assert_eq(plain.max_health, 30)
	assert_eq(plain.heal_after_won_fight(), 0)
	assert_not_null(plain.witch_passives(), "no stars (the prologue): empty passives, never null")
	assert_false(plain.witch_passives().sacrifice_unlocked, "so sacrificing stays locked")
#endregion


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
		assert_true(chart.star_cap() <= chart.total_ranks(), "%s: the cap fits the ranks" % where)
		assert_true(chart.star_cap() >= 1, "%s: some star can be bought" % where)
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
			assert_true(star.max_rank >= 1 and star.max_rank <= 3, "%s: %s has a rank count of 1..3" % [where, star.id])
			if star.id != chart.root_star:
				assert_true(constellation_ids.has(star.constellation), "%s: %s's constellation exists" % [where, star.id])
				assert_false(star.requires.is_empty(), "%s: %s connects to the chart" % [where, star.id])
		for star: StarData in chart.stars:
			if star == null:
				continue
			for required: StringName in star.requires:
				assert_true(ids.has(required), "%s: %s requires an existing star (%s)" % [where, star.id, required])
	assert_true(charts > 0, "some familiar has a star chart")
