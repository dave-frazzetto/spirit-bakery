extends GutTest
## Applying a finished shift to GameState (PRD pastry-time-timing-bar): consume once, add the pastries (a jinxed slot
## into the jinxed stack), spoil the rest, lock the table, open the shop.

const K := preload("res://tests/support/night_shift_kit.gd")
const Z := TimingBarData.Zone

var _bun: RecipeData
var _cake: RecipeData


func before_each() -> void:
	GameState.start_new_game()
	_bun = K.recipe(&"bun", {&"flour": 2, &"sugar": 1})
	_cake = K.recipe(&"cake", {&"flour": 1})


func _result(zone: int, buns: int) -> ShiftResult:
	return ShiftResult.new(K.plan([[_bun, buns]]), K.zones([zone]))


func test_apply_consumes_adds_spoils_and_locks() -> void:
	GameState.add_ingredients({&"flour": 5, &"sugar": 3, &"bat_wings": 2} as Dictionary[StringName, int])
	GameState.add_crafted_good(&"old_cake", 1)
	GameState.pending_shift = K.plan([[_bun, 2]])
	var result: ShiftResult = _result(Z.PERFECT, 2)
	NightShift.apply(result, K.settings())
	assert_eq(result.lines.size(), 1)
	var expected: int = 2 + YieldCalculator.slot_bonus(2, Z.PERFECT, K.settings())
	assert_eq(result.lines[0].total(), expected, "2 planned buns plus the Perfect bonus")
	assert_eq(GameState.get_crafted_count(&"bun"), expected)
	assert_eq(GameState.get_crafted_count(&"old_cake"), 1, "pastries never spoil")
	assert_true(GameState.ingredients.is_empty(), "inventory empty after the shift")
	assert_eq(result.spoiled, {&"flour": 1, &"sugar": 1, &"bat_wings": 2})
	assert_eq(GameState.compost, {&"flour": 1, &"sugar": 1, &"bat_wings": 2})
	assert_true(GameState.shift_locked)
	assert_null(GameState.pending_shift)
	assert_true(result.applied)


func test_a_jinxed_slot_goes_to_its_own_stack_the_others_stay_normal() -> void:
	GameState.add_ingredients({&"flour": 10, &"sugar": 5} as Dictionary[StringName, int])
	var result := ShiftResult.new(K.plan([[_bun, 3], [_cake, 2]]), K.zones([Z.JINXED, Z.NORMAL]))
	NightShift.apply(result, K.settings())
	assert_eq(GameState.get_jinxed_count(&"bun"), 3, "the jinxed slot's pastries, no bonus")
	assert_eq(GameState.get_crafted_count(&"bun"), 0, "none of them in the normal stack")
	assert_eq(GameState.get_crafted_count(&"cake"), 2)
	assert_eq(GameState.get_jinxed_count(&"cake"), 0)
	assert_eq(result.jinxed_pastries(), 3)


func test_apply_is_idempotent() -> void:
	GameState.add_ingredients({&"flour": 4, &"sugar": 2} as Dictionary[StringName, int])
	var result: ShiftResult = _result(Z.NORMAL, 1)
	NightShift.apply(result, K.settings())
	GameState.add_ingredients({&"flour": 4, &"sugar": 2} as Dictionary[StringName, int])
	NightShift.apply(result, K.settings())
	assert_eq(GameState.get_crafted_count(&"bun"), 1, "pastries added once")
	assert_eq(GameState.get_ingredient_count(&"flour"), 4, "nothing consumed or spoiled the second time")
	assert_eq(GameState.compost, {&"flour": 2, &"sugar": 1})


func test_compost_accumulates_over_shifts() -> void:
	GameState.add_ingredients({&"flour": 3, &"sugar": 1} as Dictionary[StringName, int])
	NightShift.apply(_result(Z.NORMAL, 1), K.settings())
	GameState.shift_locked = false
	GameState.add_ingredients({&"flour": 5, &"sugar": 1} as Dictionary[StringName, int])
	NightShift.apply(_result(Z.NORMAL, 1), K.settings())
	assert_eq(GameState.compost, {&"flour": 4})


func test_run_end_no_longer_unlocks_the_shift() -> void:
	GameState.shift_locked = true
	EventBus.run_ended.emit(false)
	assert_true(GameState.shift_locked, "the table stays locked until the next day")


func test_apply_opens_the_shop() -> void:
	GameState.add_ingredients({&"flour": 2, &"sugar": 1} as Dictionary[StringName, int])
	assert_false(GameState.shop_open)
	NightShift.apply(_result(Z.NORMAL, 1), K.settings())
	assert_true(GameState.shop_open, "the shop opens when Pastry Time ends")
	assert_true(DayCycle.shop_available(), "today's session can be held")
	assert_true(GameState.shop_log.is_empty(), "no customer resolved")


func test_bedtime_composts_jinxed_pastries_too() -> void:
	GameState.add_crafted_good(&"bun", 2)
	GameState.add_jinxed_good(&"bun", 3)
	var moved: Dictionary[StringName, int] = GameState.compost_all_crafted_goods()
	assert_eq(moved.get(&"bun", 0), 5)
	assert_eq(GameState.get_compost_count(&"bun"), 5)
	assert_true(GameState.jinxed_goods.is_empty())


func test_new_game_resets_night_shift_state() -> void:
	GameState.compost = {&"flour": 3}
	GameState.shift_locked = true
	GameState.pending_shift = K.plan([[_bun, 1]])
	GameState.last_shift_result = ShiftResult.new()
	GameState.add_jinxed_good(&"bun", 2)
	GameState.start_new_game()
	assert_true(GameState.compost.is_empty())
	assert_false(GameState.shift_locked)
	assert_null(GameState.pending_shift)
	assert_null(GameState.last_shift_result)
	assert_true(GameState.jinxed_goods.is_empty())
	var d: Dictionary = GameState.to_dict()
	assert_true(d.has("compost"))
	assert_true(d.has("shift_locked"))
	assert_true(d.has("jinxed_goods"))
