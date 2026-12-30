extends RoutedTest
## PRD cafe-and-popularity stage 2 (FR-12..FR-22): a live shop session through the real shop front scene. The shop
## is opened at the sign, the witch carries pastries from the counter to the seated guests
## until the session ends on its own, the end card shows and the witch goes home. Flow only: no balance numbers, and
## the stock is derived from the recipe book so tuning never breaks it.


## Plenty of every pastry for the guests.
func _stock_plenty() -> void:
	for recipe: RecipeData in DayCycle.book().recipes:
		if recipe != null and recipe.id != &"":
			GameState.add_crafted_good(recipe.id, 40)


func _open_shop_front() -> ShopFront:
	see_shop_onboarding()
	_stock_plenty()
	DayCycle.open_shop()
	return await route(&"shop_front") as ShopFront


func test_a_cafe_session_is_played_to_its_end_card_and_back_to_the_bakery() -> void:
	var shop: ShopFront = await _open_shop_front()
	assert_not_null(shop)
	assert_gt(shop.seat_count(), 0, "the tables have chairs")
	assert_true(shop.can_open(), "Pastry Time done: the shop can open")
	assert_eq(shop.get_sign_text(), shop.closed_sign_text, "closed until the witch opens it")
	var obols_before: int = GameState.obols
	var popularity_before: int = GameState.popularity

	assert_true(shop.open_shop(), "the sign opens the shop")
	assert_true(GameState.shop_session_done_today, "one session a day")
	assert_false(shop.can_open())
	assert_eq(shop.get_sign_text(), shop.open_sign_text)
	var session: CafeSession = shop.get_session()
	assert_gt(session.guests_total(), 0, "guests come from day one")
	assert_eq(session.seat_count(), shop.seat_count())


	var served: int = 0
	var bubbles_seen: int = 0
	for step: int in 4000:
		if session.is_ended():
			break
		shop.seat_guests_now()
		for g: CafeSession.Guest in session.seated_guests():
			if g.state != CafeSession.GuestState.SEATED:
				continue
			for bubble: CafeSession.Bubble in g.open_bubbles(CafeSession.ItemKind.PASTRY):
				if shop.guest_bubble(g.id) != null:
					bubbles_seen += 1
				assert_true(shop.pick_up(bubble.id), "the witch takes the pastry from the counter")
				assert_eq(shop.held_item_names().size(), 1, "the carried pastry floats beside the witch")
				assert_gt(shop.deliver_at(shop.table_of_seat(g.seat)), -1, "served at the guest's table")
				assert_true(shop.held_item_names().is_empty(), "hands empty after serving")
				served += 1
		shop.step_session(1.0)

	assert_true(session.is_ended(), "the session ends on its own")
	assert_true(session.end_reason() in [CafeSession.EndReason.NATURAL, CafeSession.EndReason.TIME_UP],
			"it ends on its own: every guest served, or the shift clock ran out")
	assert_gt(served, 0, "guests were served")
	assert_eq(bubbles_seen, served, "every seated guest showed its order bubble")
	await wait_process_frames(2)
	assert_true(shop.is_end_card_shown(), "the session ends with its card")
	assert_gt(GameState.obols, obols_before, "the session earned Obols")
	assert_gt(GameState.popularity, popularity_before, "good service raised popularity")
	assert_eq(shop.get_sign_text(), shop.closed_sign_text, "closed again")

	shop.continue_after_card()
	assert_false(shop.is_end_card_shown())
	assert_false(shop.open_shop(), "no second session today")
	shop.go_to_kitchen()
	assert_not_null(await wait_for_scene(&"bakery"), "the kitchen door goes home")


func test_leaving_mid_session_asks_first_then_closes_the_shop() -> void:
	var shop: ShopFront = await _open_shop_front()
	assert_true(shop.open_shop())
	shop.step_session(2.0)
	assert_true(shop.is_session_running())
	var carried: StringName = shop.get_session().stock().keys()[0]
	assert_true(shop.pick_up(carried))

	shop.go_to_kitchen()
	assert_true(shop.get_hud().is_leave_confirm_shown(), "leaving mid-session asks first")
	assert_eq(SceneRouter.current_scene_id, &"shop_front", "nothing happens before the answer")
	shop.leave_now()
	assert_false(shop.is_session_running(), "leaving closes the shop")
	assert_eq(shop.get_session().end_reason(), CafeSession.EndReason.CLOSED)
	assert_true(shop.held_item_names().is_empty(), "the carried pastry went back to its tray")
	assert_true(shop.is_end_card_shown(), "a closed session shows its card too")
	shop.continue_after_card()
	assert_not_null(await wait_for_scene(&"bakery"), "Continue then goes home")


## ADR guests-without-a-chair-buy-at-the-counter-from-the-familiar: at full popularity more guests come than there are
## chairs. The familiar stands at his post and sells by himself while the witch does nothing.
func test_the_familiar_sells_at_the_counter_by_himself() -> void:
	Popularity.set_value(DayCycle.bakery_settings().popularity_max)
	var shop: ShopFront = await _open_shop_front()
	var post: Vector3 = (shop.get_node("%FamiliarPost") as Node3D).global_position
	assert_true(shop.get_familiar().following, "before opening he follows her")
	assert_true(shop.open_shop())
	var session: CafeSession = shop.get_session()
	assert_eq(session.table_guests_total(), shop.seat_count(), "one guest per chair")
	assert_gt(session.counter_guests_total(), 0, "the others go to the counter")
	assert_eq(shop.counter_line().size(), 1, "the first one comes at once")
	var front: Vector3 = (shop.get_node("%CounterLineSpot") as Node3D).global_position
	assert_almost_eq(shop.guest_destination(shop.counter_line()[0]).distance_to(front), 0.0, 0.05)
	await wait_seconds(0.8)
	assert_false(shop.get_familiar().following)
	assert_almost_eq(shop.get_familiar().global_position.distance_to(post), 0.0, 0.05, "he stands behind the counter")

	var obols_before: int = GameState.obols
	shop.step_session(DayCycle.bakery_settings().counter_serving_seconds + 1.0)
	assert_gt(session.summary().counter_sold, 0, "he sold without her doing anything")
	assert_eq(GameState.obols - obols_before, session.summary().counter_obols, "the money is hers at once")
	assert_eq(GameState.shop_log[-1].kind, ShopCustomer.Kind.COUNTER)
	assert_true(session.guests_arrived() > session.table_guests_total())

	shop.close_shop()
	assert_true(shop.is_end_card_shown())
	assert_true(shop.get_hud().get_end_card().is_counter_shown(), "the card shows the counter apart")
	assert_eq(GameState.obols - obols_before, session.summary().total_obols(), "closing early keeps the sales")
	shop.continue_after_card()
	await wait_seconds(0.8)
	assert_true(shop.get_familiar().following, "he follows her again")


func test_the_counter_line_of_the_familiar_shows_once() -> void:
	Popularity.set_value(DayCycle.bakery_settings().popularity_max)
	see_shop_onboarding()
	GameState.set_flag(ShopOnboarding.COUNTER_FLAG, false)
	_stock_plenty()
	DayCycle.open_shop()
	var shop: ShopFront = await route(&"shop_front") as ShopFront
	# Where she opens the shop: the counter's left end is on screen.
	shop.get_witch().global_position = Vector3(-4.0, shop.get_witch().global_position.y, 0.2)
	await wait_seconds(1.0)
	assert_true(shop.open_shop())
	var tour: GuidedTour = shop.get_node("%GuidedTour")
	for i: int in 600:
		if tour.is_running():
			break
		await get_tree().process_frame
	assert_true(tour.is_running(), "he says it at the first guest who stands at the counter")
	var left: float = shop.get_session().time_left()
	await wait_seconds(0.3)
	assert_eq(shop.get_session().time_left(), left, "the cafe is frozen meanwhile")
	tour.advance()
	assert_false(tour.is_running())
	assert_true(GameState.get_flag(ShopOnboarding.COUNTER_FLAG))
	shop.close_shop()
