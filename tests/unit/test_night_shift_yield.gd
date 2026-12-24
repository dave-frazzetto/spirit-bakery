extends GutTest
## Yield per plan slot from the zone its timing bar landed on (PRD pastry-time-timing-bar).

const K := preload("res://tests/support/night_shift_kit.gd")
const Z := TimingBarData.Zone

var _settings: PastryTimeSettings


func before_each() -> void:
	_settings = K.settings()


func _lines(pairs: Array, zones: Array, extra: int = 0) -> Array[YieldLine]:
	return YieldCalculator.calculate(K.plan(pairs), K.zones(zones), _settings, extra)


func test_normal_gives_the_planned_pastries_only() -> void:
	var bun: RecipeData = K.recipe(&"bun", {&"flour": 1})
	var lines: Array[YieldLine] = _lines([[bun, 10]], [Z.NORMAL])
	assert_eq(lines.size(), 1)
	assert_eq(lines[0].total(), 10)
	assert_eq(lines[0].bonus, 0)
	assert_false(lines[0].is_jinxed())


func test_good_and_perfect_bonus_is_a_rounded_share_with_at_least_one() -> void:
	var bun: RecipeData = K.recipe(&"bun", {&"flour": 1})
	assert_eq(_lines([[bun, 20]], [Z.GOOD])[0].bonus, roundi(20 * _settings.good_bonus))
	assert_eq(_lines([[bun, 6]], [Z.PERFECT])[0].bonus, roundi(6 * _settings.perfect_bonus))
	assert_eq(_lines([[bun, 1]], [Z.GOOD])[0].bonus, 1, "minimum 1")
	assert_eq(_lines([[bun, 1]], [Z.PERFECT])[0].bonus, 1, "minimum 1")


func test_jinxed_is_the_base_amount_all_jinxed_upgrades_included() -> void:
	var bun: RecipeData = K.recipe(&"bun", {&"flour": 1})
	var line: YieldLine = _lines([[bun, 4]], [Z.JINXED], 2)[0]
	assert_eq(line.bonus, 0, "no bonus")
	assert_eq(line.upgrade_bonus, 2, "upgrade pastries still added")
	assert_true(line.is_jinxed(), "the whole line is jinxed")


func test_each_slot_is_scored_on_its_own_zone_in_slot_order() -> void:
	var bun: RecipeData = K.recipe(&"bun", {&"flour": 1})
	var cake: RecipeData = K.recipe(&"cake", {&"flour": 1})
	var lines: Array[YieldLine] = _lines([[cake, 2], [bun, 4]], [Z.PERFECT])
	assert_eq(lines.size(), 2)
	assert_eq(lines[0].recipe, cake)
	assert_eq(lines[0].zone, Z.PERFECT)
	assert_eq(lines[1].zone, Z.NORMAL, "a slot with no zone recorded is normal")
	assert_eq(lines[1].total(), 4)


func test_empty_plan_has_no_lines() -> void:
	assert_true(_lines([], []).is_empty())


func test_best_zone_ignores_jinxed() -> void:
	assert_eq(ShiftResult.new(null, K.zones([Z.JINXED, Z.GOOD])).best_zone(), Z.GOOD)
	assert_eq(ShiftResult.new(null, K.zones([Z.GOOD, Z.PERFECT])).best_zone(), Z.PERFECT)
	assert_eq(ShiftResult.new(null, K.zones([Z.JINXED])).best_zone(), Z.NORMAL)
