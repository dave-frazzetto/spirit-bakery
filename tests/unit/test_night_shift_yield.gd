extends GutTest
## Yield per plan slot, baked or jinxed (SDD 14, "Results per slot").

const K := preload("res://tests/support/night_shift_kit.gd")


func _lines(pairs: Array, jinxed: Array, extra: int = 0) -> Array[YieldLine]:
	return YieldCalculator.calculate(K.plan(pairs), K.jinxed(jinxed), extra)


func test_baked_gives_the_slot_count() -> void:
	var bun: RecipeData = K.recipe(&"bun", {&"ghostwheat": 1})
	var lines: Array[YieldLine] = _lines([[bun, 10]], [false])
	assert_eq(lines.size(), 1)
	assert_eq(lines[0].total(), 10, "no bonus")
	assert_false(lines[0].is_jinxed())


func test_jinxed_gives_the_slot_count_all_jinxed() -> void:
	var bun: RecipeData = K.recipe(&"bun", {&"ghostwheat": 1})
	var line: YieldLine = _lines([[bun, 4]], [true])[0]
	assert_eq(line.total(), 4)
	assert_true(line.is_jinxed())


func test_upgrade_pastries_are_added_and_jinxed_with_the_slot() -> void:
	var bun: RecipeData = K.recipe(&"bun", {&"ghostwheat": 1})
	var lines: Array[YieldLine] = _lines([[bun, 4], [bun, 1]], [true, false], 2)
	assert_eq(lines[0].total(), 6)
	assert_true(lines[0].is_jinxed(), "the whole line is jinxed")
	assert_eq(lines[1].total(), 3)
	assert_false(lines[1].is_jinxed())


func test_each_slot_has_its_own_outcome_in_slot_order() -> void:
	var bun: RecipeData = K.recipe(&"bun", {&"ghostwheat": 1})
	var cake: RecipeData = K.recipe(&"cake", {&"ghostwheat": 1})
	var lines: Array[YieldLine] = _lines([[cake, 2], [bun, 4]], [true])
	assert_eq(lines.size(), 2)
	assert_eq(lines[0].recipe, cake)
	assert_true(lines[0].is_jinxed())
	assert_false(lines[1].is_jinxed(), "a slot with no outcome recorded is baked")


func test_empty_plan_has_no_lines() -> void:
	assert_true(_lines([], []).is_empty())


func test_a_result_knows_its_jinxed_slots() -> void:
	var result := ShiftResult.new(null, K.jinxed([false, true]))
	assert_false(result.slot_jinxed(0))
	assert_true(result.slot_jinxed(1))
	assert_false(result.slot_jinxed(2))
	assert_true(result.any_jinxed())
	assert_false(ShiftResult.new(null, K.jinxed([false])).any_jinxed())
