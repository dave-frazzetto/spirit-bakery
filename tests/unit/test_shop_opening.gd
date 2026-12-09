extends GutTest
## ShopOpening: orders all or nothing in board order, skipping collected (null) orders (PRD bakery-day-loop FR-7,
## PRD cafe-and-popularity FR-5, FR-13).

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


func _stock(d: Dictionary) -> Dictionary[StringName, int]:
	var s: Dictionary[StringName, int] = {}
	s.assign(d)
	return s


func test_orders_fill_in_board_order_all_or_nothing() -> void:
	var orders: Array[CustomerOrder] = [CustomerOrder.new(_bun, 3, "A"), CustomerOrder.new(_bun, 3, "B"),
			CustomerOrder.new(_tart, 1, "C")] as Array[CustomerOrder]
	var events: Array[ShopCustomer] = ShopOpening.resolve(orders, _stock({&"bun": 5, &"tart": 1}))
	assert_eq(events.size(), 3)
	assert_true(events[0].success, "first order filled")
	assert_eq(events[0].obols, 12)
	assert_false(events[1].success, "only 2 buns left: no partial fill")
	assert_eq(events[1].obols, 0)
	assert_eq(events[1].order_index, 1)
	assert_eq(events[1].missing, 1, "3 wanted, 2 left")
	assert_eq(events[0].missing, 0)
	assert_eq(events[0].taken_id, &"bun", "a filled order takes its pastries")
	assert_eq(events[0].pastries_taken(), 3)
	assert_eq(events[1].pastries_taken(), 0, "a failed order takes nothing")
	assert_true(events[2].success)
	assert_eq(ShopOpening.remaining_stock(_stock({&"bun": 5, &"tart": 1}), events), _stock({&"bun": 2}))


func test_null_orders_are_skipped_and_keep_their_index() -> void:
	var orders: Array[CustomerOrder] = [null, CustomerOrder.new(_bun, 1, "B")] as Array[CustomerOrder]
	var stock: Dictionary[StringName, int] = _stock({&"bun": 1})
	var events: Array[ShopCustomer] = ShopOpening.resolve(orders, stock)
	assert_eq(events.size(), 1)
	assert_eq(events[0].order_index, 1)
	assert_true(events[0].success)
	assert_eq(stock, _stock({&"bun": 1}), "the input stock is untouched")


func test_orders_filled_counts_the_plan_hint() -> void:
	var orders: Array[CustomerOrder] = [CustomerOrder.new(_bun, 4, "A"), CustomerOrder.new(_tart, 2, "B")] as Array[CustomerOrder]
	assert_eq(ShopOpening.orders_filled(orders, _stock({})), 0)
	assert_eq(ShopOpening.orders_filled(orders, _stock({&"bun": 4})), 1)
	assert_eq(ShopOpening.orders_filled(orders, _stock({&"bun": 8, &"tart": 2})), 2)
