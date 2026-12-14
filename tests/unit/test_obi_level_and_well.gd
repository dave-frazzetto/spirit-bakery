extends GutTest
## Obi's level (ObiLevel over the bones earned) and the sacrificial well (WellRules). Every number comes from
## settings built here, never from data/.


func _dungeon(per_enemy: int = 5, first: int = 1, growth: float = 1.6) -> DungeonSettings:
	var s := DungeonSettings.new()
	s.bones_per_enemy = per_enemy
	s.first_level_enemies = first
	s.level_growth = growth
	return s


func _well(base: int = 8, step: int = 4, fraction: float = 0.15, min_heal: int = 1) -> WellSettings:
	var s := WellSettings.new()
	s.base_price = base
	s.price_step = step
	s.heal_fraction = fraction
	s.min_heal = min_heal
	return s


func _run(max_hp: int = 40, health: int = 20, bones: int = 0) -> RunState:
	var run := RunState.start(null, [] as Array[CardData], max_hp, 3)
	run.set_health(health)
	run.add_bones(bones)
	return run


func test_level_costs_grow_geometrically_rounded_up() -> void:
	var s := _dungeon(5, 1, 1.6)
	var expected: Array[int] = []
	var total: int = 0
	for k: int in range(1, 8):
		total += int(ceil(5.0 * pow(1.6, k - 1) - 0.0001))
		expected.append(total)
	for k: int in range(1, 8):
		assert_eq(ObiLevel.threshold(k, s), expected[k - 1], "threshold of level %d" % k)
	assert_eq(ObiLevel.cost_of(1, s), 5, "level 1 costs one enemy's bones")
	assert_eq(ObiLevel.threshold(0, s), 0)


func test_level_for_bones_is_the_highest_threshold_reached() -> void:
	var s := _dungeon(5, 2, 1.5)
	assert_eq(ObiLevel.cost_of(1, s), 10, "first level = first_level_enemies x bones_per_enemy")
	for level: int in range(0, 6):
		var at: int = ObiLevel.threshold(level, s)
		assert_eq(ObiLevel.level_for(at, s), level, "exactly the threshold reaches level %d" % level)
		if level > 0:
			assert_eq(ObiLevel.level_for(at - 1, s), level - 1, "one bone short stays below")
	assert_eq(ObiLevel.progress(0, s), 0.0)
	assert_almost_eq(ObiLevel.progress(5, s), 0.5, 0.001)


func test_run_counts_offers_per_level_gained_and_spending_keeps_exp() -> void:
	var s := _dungeon()
	var run := _run()
	run.add_bones(ObiLevel.threshold(3, s))
	assert_eq(run.obi_level(s), 3)
	assert_eq(run.pending_level_offers(s), 3, "one offer per level gained")
	run.mark_level_offered()
	assert_eq(run.pending_level_offers(s), 2)
	run.spend_bones(run.bones)
	assert_eq(run.obi_level(s), 3, "spending bones never lowers the level")
	var added: int = run.add_bones_to_next_level(s)
	assert_eq(run.bones_gained, ObiLevel.threshold(4, s))
	assert_eq(added, ObiLevel.threshold(4, s) - ObiLevel.threshold(3, s))
	assert_eq(run.pending_level_offers(s), 3)


func test_well_price_grows_with_each_well_fed() -> void:
	var w := _well(8, 4)
	var run := _run(40, 10, 100)
	assert_eq(WellRules.price(run, w), 8)
	assert_eq(WellRules.feed(run, &"a", w)["outcome"], WellRules.Outcome.FED)
	assert_eq(WellRules.price(run, w), 12)
	run.set_health(10)
	WellRules.feed(run, &"b", w)
	assert_eq(WellRules.price(run, w), 16)
	assert_eq(run.bones, 100 - 8 - 12)
	assert_eq(run.bones_gained, 100, "feeding keeps Obi's EXP")


func test_feeding_heals_a_share_with_a_minimum_and_spends_the_well() -> void:
	var w := _well(8, 4, 0.15, 1)
	var run := _run(40, 10, 20)
	var result: Dictionary = WellRules.feed(run, &"a", w)
	assert_eq(result["healed"], RunState.heal_amount_for(40, 0.15))
	assert_eq(result["paid"], 8)
	assert_eq(WellRules.check(run, &"a", w), WellRules.Outcome.SPENT, "each well feeds once")
	assert_eq(WellRules.feed(run, &"a", w)["paid"], 0)
	var tiny := _run(4, 1, 20)
	assert_eq(WellRules.feed(tiny, &"a", w)["healed"], 1, "at least min_heal")


func test_well_refuses_the_poor_and_the_healthy() -> void:
	var w := _well(8, 4)
	var poor := _run(40, 10, 7)
	assert_eq(WellRules.feed(poor, &"a", w)["outcome"], WellRules.Outcome.CANNOT_AFFORD)
	assert_eq(poor.bones, 7)
	var healthy := _run(40, 40, 50)
	assert_eq(WellRules.feed(healthy, &"a", w)["outcome"], WellRules.Outcome.FULL_HEALTH)
	assert_eq(healthy.bones, 50, "no charity: nothing spent")
	assert_false(WellRules.is_spent(healthy, &"a"), "the well can still be fed later")
