extends GutTest
## Yield calculator (Night Shift SDD 6, 14.6, required) and shift grading thresholds (12.5).

const K := preload("res://tests/support/night_shift_kit.gd")

var _balance: RhythmBalance


func before_each() -> void:
	_balance = K.balance()


func _lines(batches: Array[RecipeData], grade: ShiftResult.Grade) -> Array[YieldLine]:
	return YieldCalculator.calculate(K.plan(batches), grade, _balance)


func test_miss_gives_base_only() -> void:
	var bun: RecipeData = K.recipe(&"bun", {&"flour": 1}, 2, 10)
	var lines: Array[YieldLine] = _lines([bun], ShiftResult.Grade.MISS)
	assert_eq(lines.size(), 1)
	assert_eq(lines[0].base, 10)
	assert_eq(lines[0].bonus, 0)
	assert_eq(lines[0].total(), 10)


func test_good_adds_15_percent_rounded() -> void:
	var bun: RecipeData = K.recipe(&"bun", {&"flour": 1}, 2, 20)
	var lines: Array[YieldLine] = _lines([bun], ShiftResult.Grade.GOOD)
	assert_eq(lines[0].bonus, 3, "20 * 0.15 = 3")
	assert_eq(lines[0].total(), 23)


func test_perfect_adds_30_percent_rounded() -> void:
	var bun: RecipeData = K.recipe(&"bun", {&"flour": 1}, 2, 10)
	assert_eq(_lines([bun], ShiftResult.Grade.PERFECT)[0].bonus, 3, "10 * 0.3 = 3")
	var cake: RecipeData = K.recipe(&"cake", {&"flour": 1}, 2, 5)
	assert_eq(_lines([cake], ShiftResult.Grade.PERFECT)[0].bonus, 2, "5 * 0.3 = 1.5 rounds to 2")
	var tart: RecipeData = K.recipe(&"tart", {&"flour": 1}, 2, 8)
	assert_eq(_lines([tart], ShiftResult.Grade.PERFECT)[0].bonus, 2, "8 * 0.3 = 2.4 rounds to 2")


func test_small_batches_get_at_least_one_bonus() -> void:
	var bun: RecipeData = K.recipe(&"bun", {&"flour": 1}, 2, 2)
	assert_eq(_lines([bun], ShiftResult.Grade.GOOD)[0].bonus, 1, "2 * 0.15 = 0.3 rounds to 0, minimum 1")
	assert_eq(_lines([bun], ShiftResult.Grade.PERFECT)[0].bonus, 1, "2 * 0.3 = 0.6 rounds to 1")
	assert_eq(_lines([bun], ShiftResult.Grade.MISS)[0].bonus, 0, "no minimum on a miss")


func test_batches_of_the_same_recipe_merge_with_bonus_per_batch() -> void:
	var bun: RecipeData = K.recipe(&"bun", {&"flour": 1}, 2, 2)
	var cake: RecipeData = K.recipe(&"cake", {&"flour": 1}, 3, 10)
	var lines: Array[YieldLine] = _lines([bun, cake, bun, bun], ShiftResult.Grade.GOOD)
	assert_eq(lines.size(), 2, "one line per recipe")
	assert_eq(lines[0].recipe, bun, "first-appearance order")
	assert_eq(lines[0].batches, 3)
	assert_eq(lines[0].base, 6)
	assert_eq(lines[0].bonus, 3, "minimum 1 applied per batch, not once per line")
	assert_eq(lines[1].recipe, cake)
	assert_eq(lines[1].batches, 1)
	assert_eq(lines[1].total(), 12, "10 + round(1.5) = 10 + 2")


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
