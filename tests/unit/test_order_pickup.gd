extends GutTest
## OrderPickup: today's order spirits all come at once when the witch enters the shop front (PRD
## cafe-and-popularity FR-12, ADR cafe-session-is-a-fixed-time-window). In-memory recipes and settings.

const E := CafeSession.EventKind

var _bun: RecipeData
var _tart: RecipeData
var _settings: BakerySettings


func before_each() -> void:
	_bun = RecipeData.new()
	_bun.id = &"bun"
	_bun.order_price = 4
	_tart = RecipeData.new()
	_tart.id = &"tart"
	_tart.order_price = 9
	_settings = BakerySettings.new()
	_settings.popularity_min = 0
	_settings.popularity_max = 100
	_settings.order_win_popularity = 4
	_settings.order_fail_factor = 0.5


func _orders(list: Array) -> Array[CustomerOrder]:
	var typed: Array[CustomerOrder] = []
	typed.assign(list)
	return typed


func test_every_order_resolves_at_once_in_board_order() -> void:
	var orders: Array[CustomerOrder] = _orders([CustomerOrder.new(_bun, 2, "A"), null,
			CustomerOrder.new(_tart, 5, "B")])
	var stock: Dictionary[StringName, int] = {&"bun": 3, &"tart": 1}
	var events: Array[CafeSession.Event] = OrderPickup.resolve(orders, stock, 10, _settings)
	assert_eq(events.size(), 4, "two spirits (the collected order is skipped): arrival then outcome")
	assert_eq(events[0].kind, E.ORDER_SPIRIT_ARRIVED)
	assert_eq(events[1].kind, E.ORDER_COLLECTED)
	assert_eq(events[1].order_index, 0)
	assert_eq(events[1].obols, orders[0].reward)
	assert_eq(events[1].stock_id, &"bun")
	assert_eq(events[1].stock_taken, 2)
	assert_eq(events[1].popularity_delta, Popularity.win_amount(_settings))
	assert_eq(events[3].kind, E.ORDER_FAILED)
	assert_eq(events[3].order_index, 2)
	assert_eq(events[3].quantity_missing, 4)
	assert_eq(events[3].popularity_delta, -Popularity.fail_amount(_settings))
	assert_eq(stock, {&"bun": 3, &"tart": 1} as Dictionary[StringName, int], "the stock is not changed")
	assert_eq(events[1].to_shop_entry().kind, ShopCustomer.Kind.ORDER)


func test_popularity_deltas_are_clamped_in_turn() -> void:
	var orders: Array[CustomerOrder] = _orders([CustomerOrder.new(_tart, 1, "A"), CustomerOrder.new(_bun, 1, "B")])
	var events: Array[CafeSession.Event] = OrderPickup.resolve(orders, {&"bun": 1} as Dictionary[StringName, int],
			0, _settings)
	assert_eq(events[1].popularity_delta, 0, "already at the bottom")
	assert_eq(events[3].popularity_delta, Popularity.win_amount(_settings))
