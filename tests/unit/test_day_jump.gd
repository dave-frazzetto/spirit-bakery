extends GutTest
## Debug "Jump to day" (DayJump over a DayProgress): the morning of day N with that day's stars in the buy order,
## Obols, popularity and upgrades; onboarding flags from day 2; spell book tabs unlocked before day N revealed.
## The schedule is built in the test; the data test checks only invariants of data/balance/day_progress.tres.

const FAM := &"fam"


func _progress() -> DayProgress:
	var p := DayProgress.new()
	p.familiar = FAM
	p.star_buy_order = [&"a", &"b", &"a"] as Array[StringName]
	for values: Array in [[0, 0, 10], [1, 5, 20], [3, 7, 40]]:
		var e := DayProgressEntry.new()
		e.stars = values[0]
		e.obols = values[1]
		e.popularity = values[2]
		p.days.append(e)
	var upgrade: BakeryUpgrade = BakeryModifiers.catalog().upgrades[0]
	p.days[2].upgrades = [upgrade.id] as Array[StringName]
	return p


func after_each() -> void:
	GameState.start_new_game()


func test_jump_builds_the_morning_of_the_day() -> void:
	var p: DayProgress = _progress()
	DayJump.apply(3, p, [&"start_flag"] as Array[StringName], [&"onboarded"] as Array[StringName])
	assert_eq(GameState.day, 3)
	assert_eq(GameState.get_star_ranks(FAM), {&"a": 2, &"b": 1} as Dictionary[StringName, int])
	assert_eq(GameState.get_stars_bought(FAM), 3)
	assert_eq(GameState.obols, 7)
	assert_eq(GameState.popularity, Popularity.clamp_value(40))
	assert_true(GameState.bakery_upgrades.has(p.days[2].upgrades[0]))
	assert_true(GameState.get_flag(&"start_flag"))
	assert_true(GameState.get_flag(&"onboarded"))


func test_day_one_skips_onboarding_and_days_past_the_schedule_keep_the_last_entry() -> void:
	DayJump.apply(1, _progress(), [&"start_flag"] as Array[StringName], [&"onboarded"] as Array[StringName])
	assert_true(GameState.get_flag(&"start_flag"))
	assert_false(GameState.get_flag(&"onboarded"))
	assert_eq(GameState.get_stars_bought(FAM), 0)
	DayJump.apply(9, _progress(), [] as Array[StringName], [] as Array[StringName])
	assert_eq(GameState.day, 9)
	assert_eq(GameState.get_stars_bought(FAM), 3)


func test_tabs_unlocked_before_the_day_are_revealed_and_today_s_tab_is_left_to_onboard() -> void:
	var unlock: int = BookTabs.unlock_day(BookTabs.FAMILIARS)
	DayJump.apply(unlock, _progress(), [] as Array[StringName], [] as Array[StringName])
	assert_false(BookTabs.is_visible(BookTabs.FAMILIARS), "today's tab keeps its onboarding")
	DayJump.apply(unlock + 1, _progress(), [] as Array[StringName], [] as Array[StringName])
	assert_true(BookTabs.is_visible(BookTabs.FAMILIARS))
	assert_false(BookTabs.needs_pulse(BookTabs.FAMILIARS))


func test_the_schedule_data_is_consistent() -> void:
	var p: DayProgress = DayJump.progress()
	assert_false(p.days.is_empty())
	var chart: StarChartData = StarChart.chart_of(p.familiar)
	assert_not_null(chart, "the schedule's familiar has a chart")
	var ids: Array[StringName] = []
	for star: StarData in chart.stars:
		ids.append(star.id)
	for id: StringName in p.star_buy_order:
		assert_true(ids.has(id), "%s is on the chart" % id)
	var last: int = 0
	for entry: DayProgressEntry in p.days:
		assert_true(entry.stars >= last, "stars never go down")
		assert_true(entry.stars <= p.star_buy_order.size())
		assert_true(entry.stars <= chart.star_cap())
		last = entry.stars
		for id: StringName in entry.upgrades:
			var upgrade: BakeryUpgrade = BakeryModifiers.catalog().find(id)
			assert_not_null(upgrade, "%s is an upgrade" % id)
			if upgrade != null:
				assert_true(upgrade.is_active(), "%s is on sale (an inactive one is dropped on load)" % id)
	var by_id: Dictionary[StringName, StarData] = {}
	for star: StarData in chart.stars:
		by_id[star.id] = star
	var lit: Dictionary[StringName, int] = {}
	for id: StringName in p.star_buy_order:
		if by_id.has(id):
			for needed: StringName in by_id[id].requires:
				assert_true(lit.get(needed, 0) > 0, "%s is bought after %s, which it requires" % [id, needed])
		lit[id] = lit.get(id, 0) + 1
	var ranks: Dictionary[StringName, int] = p.loadout_for_day(p.days.size())
	for star: StarData in chart.stars:
		assert_true(ranks.get(star.id, 0) <= star.max_rank, "%s within its max rank" % star.id)
