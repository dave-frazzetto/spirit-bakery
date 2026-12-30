extends GutTest
## Bake plan rules (PRD bake-plan-slots FR-1): recipe slots with counts, on in-memory recipes.

const K := preload("res://tests/support/night_shift_kit.gd")

var _bun: RecipeData
var _cake: RecipeData
var _tart: RecipeData


func before_each() -> void:
	GameState.start_new_game()
	_bun = K.recipe(&"bun", {&"ghostwheat": 2, &"substance": 1}, 2)
	_cake = K.recipe(&"cake", {&"ghostwheat": 1, &"spirit": 1, &"substance": 2}, 10)
	_tart = K.recipe(&"tart", {&"eyes": 1, &"substance": 1}, 5)


func _planner(inventory: Dictionary, slots: int = 3) -> BakePlanner:
	return BakePlanner.new([_bun, _cake, _tart] as Array[RecipeData], inventory, slots)


func test_add_fills_a_slot_and_plus_takes_one_pastry_of_ingredients() -> void:
	var p: BakePlanner = _planner({&"ghostwheat": 10, &"substance": 5})
	watch_signals(p)
	assert_true(p.is_empty())
	assert_eq(p.slot_count(), 3)
	assert_true(p.add(_bun))
	assert_signal_emitted(p, "changed")
	assert_eq(p.slot(0).recipe, _bun)
	assert_eq(p.slot(0).count, 1)
	assert_eq(p.remaining_ingredient(&"ghostwheat"), 8)
	assert_true(p.plus(0))
	assert_eq(p.slot(0).count, 2)
	assert_eq(p.reserved_ingredients(), {&"ghostwheat": 4, &"substance": 2})
	assert_eq(p.total_pastries(), 2)
	assert_eq(p.total_worth(), 4)


func test_a_recipe_sits_in_one_slot_only() -> void:
	var p: BakePlanner = _planner({&"ghostwheat": 10, &"substance": 5})
	p.add(_bun)
	p.add(_bun)
	assert_eq(p.filled_slots(), 1, "adding it again raises its count")
	assert_eq(p.slot(0).count, 2)
	assert_eq(p.slot_of(_bun), 0)


func test_plus_is_refused_when_the_pantry_cannot_cover_one_more() -> void:
	var p: BakePlanner = _planner({&"ghostwheat": 4, &"substance": 5})
	p.add(_bun)
	assert_true(p.can_plus(0))
	p.plus(0)
	assert_false(p.can_plus(0), "flour all reserved")
	assert_false(p.plus(0))
	assert_eq(p.slot(0).count, 2, "a refused plus changes nothing")
	assert_eq(p.block_reason(_bun), BakePlanner.BLOCK_INGREDIENTS)
	assert_eq(p.short_ingredients(_bun), [&"ghostwheat"] as Array[StringName])


func test_minus_at_one_empties_the_slot_and_keeps_the_others_in_place() -> void:
	var p: BakePlanner = _planner({&"ghostwheat": 10, &"substance": 9, &"eyes": 3})
	p.add(_bun)
	p.add(_tart)
	p.plus(0)
	p.minus(0)
	assert_eq(p.slot(0).count, 1)
	p.minus(0)
	assert_true(p.slot(0).is_empty(), "minus at 1 empties it")
	assert_eq(p.slot(1).recipe, _tart, "the other slot stays where it was")
	assert_eq(p.first_free_slot(), 0)
	assert_eq(p.remaining_ingredient(&"ghostwheat"), 10)


func test_slots_run_out() -> void:
	var p: BakePlanner = _planner({&"ghostwheat": 99, &"substance": 99, &"spirit": 9, &"eyes": 9}, 2)
	assert_true(p.add(_bun))
	assert_true(p.add(_tart))
	assert_eq(p.block_reason(_cake), BakePlanner.BLOCK_SLOTS)
	assert_false(p.add(_cake))
	assert_true(p.add(_bun), "a planned recipe still gets more")
	p.clear_slot(1)
	assert_true(p.add(_cake), "an emptied slot takes a new recipe")
	assert_eq(p.slot(1).recipe, _cake)


func test_add_at_a_given_empty_slot() -> void:
	var p: BakePlanner = _planner({&"ghostwheat": 9, &"substance": 9, &"eyes": 9})
	assert_true(p.add(_tart, 2))
	assert_eq(p.slot(2).recipe, _tart)
	assert_true(p.add(_bun, 2), "slot 2 is taken: the first free one")
	assert_eq(p.slot(0).recipe, _bun)


func test_makeable_counts_what_the_pantry_left_covers() -> void:
	var p: BakePlanner = _planner({&"ghostwheat": 7, &"substance": 3})
	assert_eq(p.makeable(_bun), 3)
	p.add(_bun)
	assert_eq(p.makeable(_bun), 2)
	assert_eq(p.makeable(_cake), 0, "no spirit")


func test_plan_snapshot_holds_only_filled_slots() -> void:
	var p: BakePlanner = _planner({&"ghostwheat": 9, &"substance": 9, &"eyes": 9})
	p.add(_tart, 1)
	p.plus(1)
	var plan: ShiftPlan = p.plan()
	assert_eq(plan.slots.size(), 1)
	assert_eq(plan.slots[0].recipe, _tart)
	assert_eq(plan.total_pastries(), 2)
	assert_eq(plan.worth(), 10)
	p.clear()
	assert_eq(plan.slots[0].count, 2, "the snapshot is a copy")
	assert_true(p.is_empty())
