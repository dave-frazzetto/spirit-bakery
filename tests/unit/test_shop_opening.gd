extends GutTest
## ShopOpening: orders all or nothing in board order, then walk-ins by demand weight, only among the recipes the
## caller allows (PRD bakery-day-loop FR-7, PRD cafe-and-popularity FR-5).

const K := preload("res://tests/support/night_shift_kit.gd")

var _bun: RecipeData
var _tart: RecipeData
var _book: RecipeBook


func before_each() -> void:
	_bun = _recipe(&"bun", 4, 2, 1.0)
	_tart = _recipe(&"tart", 6, 3, 1.0)
	_book = RecipeBook.new()
	_book.recipes = [_bun, _tart] as Array[RecipeData]


func _recipe(id: StringName, order_price: int, walk_in_price: int, demand_weight: float) -> RecipeData:
	var r: RecipeData = K.recipe(id, {&"flour": 1}, 2, 4)
	r.order_price = order_price
	r.walk_in_price = walk_in_price
	r.demand_weight = demand_weight
	return r


func _rng(seed_value: int = 1) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func _stock(d: Dictionary) -> Dictionary[StringName, int]:
	var s: Dictionary[StringName, int] = {}
	s.assign(d)
	return s


func test_orders_fill_in_board_order_all_or_nothing() -> void:
	var orders: Array[CustomerOrder] = [CustomerOrder.new(_bun, 3, "A"), CustomerOrder.new(_bun, 3, "B"),
			CustomerOrder.new(_tart, 1, "C")] as Array[CustomerOrder]
	var events: Array[ShopCustomer] = ShopOpening.resolve(orders, _stock({&"bun": 5, &"tart": 1}), 0, _book, _rng())
	assert_eq(events.size(), 3)
	assert_true(events[0].success, "first order filled")
	assert_eq(events[0].obols, 12)
	assert_false(events[1].success, "only 2 buns left: no partial fill")
	assert_eq(events[1].obols, 0)
	assert_eq(events[1].order_index, 1)
	assert_eq(events[1].missing, 1, "3 wanted, 2 left")
	assert_eq(events[0].missing, 0)
	assert_true(events[2].success)
	assert_eq(ShopOpening.remaining_stock(_stock({&"bun": 5, &"tart": 1}), events), _stock({&"bun": 2}))


func test_walk_ins_buy_leftovers_then_leave_empty_handed() -> void:
	var stock: Dictionary[StringName, int] = _stock({&"bun": 1, &"tart": 1})
	var events: Array[ShopCustomer] = ShopOpening.resolve([] as Array[CustomerOrder], stock, 3, _book, _rng())
	assert_eq(events.size(), 3)
	var bought: Dictionary = {}
	for i: int in 2:
		assert_eq(events[i].kind, ShopCustomer.Kind.WALK_IN)
		assert_true(events[i].success)
		assert_eq(events[i].quantity, 1)
		assert_eq(events[i].order_index, -1)
		bought[events[i].recipe_id] = true
		var price: int = _bun.walk_in_price if events[i].recipe_id == &"bun" else _tart.walk_in_price
		assert_eq(events[i].obols, price, "walk-ins pay the walk-in price")
	assert_eq(bought.size(), 2, "one of each sold")
	assert_false(events[2].success, "nothing left")
	assert_eq(events[2].recipe_id, &"")
	assert_eq(events[2].obols, 0)
	assert_true(ShopOpening.remaining_stock(stock, events).is_empty())
	assert_eq(stock, _stock({&"bun": 1, &"tart": 1}), "the input stock is untouched")


func test_walk_ins_come_after_orders_and_never_pick_demand_zero() -> void:
	_tart.demand_weight = 0.0
	var orders: Array[CustomerOrder] = [CustomerOrder.new(_bun, 1, "A")] as Array[CustomerOrder]
	for s: int in 30:
		var events: Array[ShopCustomer] = ShopOpening.resolve(orders, _stock({&"bun": 2, &"tart": 5}), 2, _book, _rng(s))
		assert_eq(events[0].kind, ShopCustomer.Kind.ORDER)
		assert_true(events[0].success)
		assert_eq(events[1].recipe_id, &"bun", "the one bun left")
		assert_false(events[2].success, "tarts are never picked at demand weight 0")


func test_walk_ins_only_pick_recipes_the_filter_allows() -> void:
	var only_buns := func(recipe: RecipeData) -> bool: return recipe.id == &"bun"
	for s: int in 20:
		var events: Array[ShopCustomer] = ShopOpening.resolve([] as Array[CustomerOrder],
				_stock({&"bun": 1, &"tart": 5}), 3, _book, _rng(s), [], [], only_buns)
		assert_eq(events[0].recipe_id, &"bun", "the bun is allowed")
		assert_false(events[1].success, "tarts are filtered out")
		assert_false(events[2].success)


func test_same_seed_same_opening() -> void:
	var stock: Dictionary[StringName, int] = _stock({&"bun": 10, &"tart": 10})
	var a: Array[ShopCustomer] = ShopOpening.resolve([] as Array[CustomerOrder], stock, 6, _book, _rng(9))
	var b: Array[ShopCustomer] = ShopOpening.resolve([] as Array[CustomerOrder], stock, 6, _book, _rng(9))
	for i: int in a.size():
		assert_eq(a[i].recipe_id, b[i].recipe_id)


func test_orders_filled_counts_the_plan_hint() -> void:
	var orders: Array[CustomerOrder] = [CustomerOrder.new(_bun, 4, "A"), CustomerOrder.new(_tart, 2, "B")] as Array[CustomerOrder]
	assert_eq(ShopOpening.orders_filled(orders, _stock({})), 0)
	assert_eq(ShopOpening.orders_filled(orders, _stock({&"bun": 4})), 1)
	assert_eq(ShopOpening.orders_filled(orders, _stock({&"bun": 8, &"tart": 2})), 2)
