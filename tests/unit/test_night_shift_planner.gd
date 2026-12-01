extends GutTest
## Shift planner rules (Night Shift SDD 11.5, 16.1, 16.3) on in-memory recipes.

const K := preload("res://tests/support/night_shift_kit.gd")

var _bun: RecipeData
var _cake: RecipeData


func before_each() -> void:
	GameState.start_new_game()
	_bun = K.recipe(&"bun", {&"flour": 2, &"sugar": 1}, 2, 4)
	_cake = K.recipe(&"cake", {&"flour": 1, &"spirit": 1}, 4, 2)


func _planner(inventory: Dictionary, slots: int = 8) -> ShiftPlanner:
	return ShiftPlanner.new([_bun, _cake] as Array[RecipeData], inventory, slots)


func test_add_reserves_slots_and_ingredients() -> void:
	var p: ShiftPlanner = _planner({&"flour": 10, &"sugar": 5, &"spirit": 1})
	watch_signals(p)
	assert_true(p.is_empty())
	assert_true(p.add(_bun))
	assert_signal_emitted(p, "changed")
	assert_eq(p.used_slots(), 2)
	assert_eq(p.remaining_slots(), 6)
	assert_eq(p.remaining_ingredient(&"flour"), 8)
	assert_eq(p.remaining_ingredient(&"sugar"), 4)
	assert_true(p.add(_bun), "same recipe twice")
	assert_eq(p.used_slots(), 4)
	assert_eq(p.remaining_ingredient(&"flour"), 6)
	assert_eq(p.plan().batches.size(), 2)
	assert_eq(p.plan().reserved_ingredients(), {&"flour": 4, &"sugar": 2})


func test_remove_returns_slots_and_ingredients() -> void:
	var p: ShiftPlanner = _planner({&"flour": 10, &"sugar": 5, &"spirit": 1})
	p.add(_bun)
	p.add(_cake)
	p.remove_at(0)
	assert_eq(p.batches(), [_cake] as Array[RecipeData])
	assert_eq(p.used_slots(), 4)
	assert_eq(p.remaining_ingredient(&"flour"), 9)
	assert_eq(p.remaining_ingredient(&"sugar"), 5)
	p.remove_at(5)
	assert_eq(p.batches().size(), 1, "out of range does nothing")


func test_block_reasons() -> void:
	var p: ShiftPlanner = _planner({&"flour": 10, &"sugar": 5})
	assert_eq(p.block_reason(_bun), &"")
	assert_eq(p.block_reason(_cake), &"ingredients", "no spirit")
	p.add(_bun)
	p.add(_bun)
	p.add(_bun)
	assert_eq(p.remaining_slots(), 2)
	assert_eq(p.block_reason(_cake), &"slots", "slots are checked first")
	assert_eq(p.block_reason(_bun), &"", "flour 4 and sugar 2 left, 2 slots left")


func test_ingredients_run_out_through_reservations() -> void:
	var p: ShiftPlanner = _planner({&"flour": 4, &"sugar": 5}, 24)
	assert_true(p.add(_bun))
	assert_true(p.add(_bun))
	assert_eq(p.block_reason(_bun), &"ingredients", "both flour reserved")
	assert_false(p.add(_bun))
	assert_eq(p.batches().size(), 2, "a blocked add changes nothing")


func test_slots_run_out() -> void:
	var p: ShiftPlanner = _planner({&"flour": 99, &"sugar": 99}, 5)
	assert_true(p.add(_bun))
	assert_true(p.add(_bun))
	assert_eq(p.block_reason(_bun), &"slots", "1 slot left, bun costs 2")
	assert_false(p.add(_bun))


func test_no_ingredients_blocks_everything() -> void:
	var p: ShiftPlanner = _planner({})
	assert_false(p.can_add(_bun))
	assert_false(p.can_add(_cake))
	assert_false(p.could_add_more())


func test_could_add_more_matches_can_add() -> void:
	var p: ShiftPlanner = _planner({&"flour": 3, &"sugar": 1, &"spirit": 1})
	assert_true(p.could_add_more())
	p.add(_bun)
	assert_true(p.could_add_more(), "the cake still fits: 6 slots, 1 flour, 1 spirit")
	p.add(_cake)
	assert_eq(p.remaining_slots(), 2)
	assert_false(p.could_add_more(), "free slots but nothing affordable")


func test_planner_does_not_touch_the_inventory() -> void:
	GameState.add_ingredients({&"flour": 4, &"sugar": 2} as Dictionary[StringName, int])
	var p: ShiftPlanner = _planner(GameState.ingredients)
	p.add(_bun)
	assert_eq(GameState.get_ingredient_count(&"flour"), 4, "reserved, not consumed")
