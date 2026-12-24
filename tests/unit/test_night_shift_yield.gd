extends GutTest
## Yield calculator (PRD bake-plan-slots: one line per recipe slot) and shift grading thresholds (12.5).

const K := preload("res://tests/support/night_shift_kit.gd")

var _balance: RhythmBalance


func before_each() -> void:
	_balance = K.balance()


func _lines(pairs: Array, grade: ShiftResult.Grade) -> Array[YieldLine]:
	return YieldCalculator.calculate(K.plan(pairs), grade, _balance)


func test_miss_gives_the_planned_pastries_only() -> void:
	var bun: RecipeData = K.recipe(&"bun", {&"flour": 1})
	var lines: Array[YieldLine] = _lines([[bun, 10]], ShiftResult.Grade.MISS)
	assert_eq(lines.size(), 1)
	assert_eq(lines[0].base, 10)
	assert_eq(lines[0].bonus, 0)
	assert_eq(lines[0].total(), 10)


func test_grade_bonus_is_a_rounded_share_of_the_slot_with_at_least_one() -> void:
	var bun: RecipeData = K.recipe(&"bun", {&"flour": 1})
	assert_eq(_lines([[bun, 20]], ShiftResult.Grade.GOOD)[0].bonus, roundi(20 * _balance.good_bonus))
	assert_eq(_lines([[bun, 5]], ShiftResult.Grade.PERFECT)[0].bonus, roundi(5 * _balance.perfect_bonus))
	assert_eq(_lines([[bun, 1]], ShiftResult.Grade.GOOD)[0].bonus, 1, "minimum 1")
	assert_eq(_lines([[bun, 1]], ShiftResult.Grade.MISS)[0].bonus, 0, "no minimum on a miss")


func test_one_line_per_filled_slot_in_slot_order() -> void:
	var bun: RecipeData = K.recipe(&"bun", {&"flour": 1})
	var cake: RecipeData = K.recipe(&"cake", {&"flour": 1})
	var lines: Array[YieldLine] = _lines([[cake, 2], [bun, 3]], ShiftResult.Grade.MISS)
	assert_eq(lines.size(), 2)
	assert_eq(lines[0].recipe, cake)
	assert_eq(lines[1].recipe, bun)
	assert_eq(lines[1].total(), 3)


func test_empty_plan_has_no_lines() -> void:
	assert_true(_lines([], ShiftResult.Grade.PERFECT).is_empty())


func test_grade_thresholds() -> void:
	assert_eq(ShiftGrading.grade_for(0.0, _balance), ShiftResult.Grade.MISS)
	assert_eq(ShiftGrading.grade_for(0.49, _balance), ShiftResult.Grade.MISS)
	assert_eq(ShiftGrading.grade_for(0.5, _balance), ShiftResult.Grade.GOOD)
	assert_eq(ShiftGrading.grade_for(0.69, _balance), ShiftResult.Grade.GOOD)
	assert_eq(ShiftGrading.grade_for(0.7, _balance), ShiftResult.Grade.PERFECT)
	assert_eq(ShiftGrading.grade_for(1.0, _balance), ShiftResult.Grade.PERFECT)
	var stepped: float = 0.0
	for i: int in 7:
		stepped += 0.1
	assert_eq(ShiftGrading.grade_for(stepped, _balance), ShiftResult.Grade.PERFECT, "float steps landing on 0.7 count")


func test_bonus_for_grade_reads_balance() -> void:
	_balance.good_bonus = 0.2
	assert_almost_eq(ShiftGrading.bonus_for(ShiftResult.Grade.GOOD, _balance), 0.2, 0.0001)
	assert_almost_eq(ShiftGrading.bonus_for(ShiftResult.Grade.PERFECT, _balance), 0.3, 0.0001)
	assert_eq(ShiftGrading.bonus_for(ShiftResult.Grade.MISS, _balance), 0.0)


func test_meter_fills_drops_and_clamps() -> void:
	var meter := BakingMeter.new(K.balance(0.3, 0.15))
	watch_signals(meter)
	meter.miss()
	assert_eq(meter.level, 0.0, "never below 0")
	meter.hit()
	meter.hit()
	assert_almost_eq(meter.level, 0.6, 0.0001)
	assert_eq(meter.grade(), ShiftResult.Grade.GOOD)
	meter.miss()
	assert_almost_eq(meter.level, 0.45, 0.0001)
	for i: int in 5:
		meter.hit()
	assert_eq(meter.level, 1.0, "never above 1")
	assert_eq(meter.grade(), ShiftResult.Grade.PERFECT)
	assert_signal_emitted(meter, "changed")
	meter.reset()
	assert_eq(meter.level, 0.0)
