extends GutTest
## Which part of the shop's onboarding is due ([ShopOnboarding]).


func before_each() -> void:
	GameState.start_new_game()


func after_each() -> void:
	GameState.start_new_game()


func test_nothing_is_due_before_the_first_bake() -> void:
	assert_false(ShopOnboarding.door_hint_due())
	assert_false(ShopOnboarding.open_tour_due())
	assert_false(ShopOnboarding.sleep_tour_due())


func test_the_parts_come_due_in_order_and_only_once() -> void:
	DayCycle.open_shop()
	assert_true(ShopOnboarding.door_hint_due())
	assert_true(ShopOnboarding.open_tour_due())
	GameState.set_flag(ShopOnboarding.OPEN_FLAG)
	assert_false(ShopOnboarding.open_tour_due())
	assert_true(ShopOnboarding.door_hint_due(), "she has not opened the shop yet")
	assert_false(ShopOnboarding.sleep_tour_due())
	DayCycle.begin_shop_session()
	assert_false(ShopOnboarding.door_hint_due(), "today's session is held")
	assert_true(ShopOnboarding.serve_tour_due())
	GameState.set_flag(ShopOnboarding.SERVE_FLAG)
	assert_false(ShopOnboarding.serve_tour_due())
	assert_true(ShopOnboarding.sleep_tour_due())
	GameState.set_flag(ShopOnboarding.SLEEP_FLAG)
	DayCycle.sleep()
	DayCycle.open_shop()
	assert_false(ShopOnboarding.door_hint_due())
	assert_false(ShopOnboarding.open_tour_due())
	assert_false(ShopOnboarding.sleep_tour_due())


func test_the_counter_part_comes_after_the_serving_part_and_once() -> void:
	assert_false(ShopOnboarding.counter_tour_due(), "serving first")
	GameState.set_flag(ShopOnboarding.SERVE_FLAG)
	assert_true(ShopOnboarding.counter_tour_due())
	GameState.set_flag(ShopOnboarding.COUNTER_FLAG)
	assert_false(ShopOnboarding.counter_tour_due())
