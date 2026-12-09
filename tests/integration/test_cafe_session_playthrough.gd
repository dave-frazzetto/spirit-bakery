extends RoutedTest
## PRD cafe-and-popularity stage 2 (FR-12..FR-22): a live shop session through the real shop front scene. The shop
## is opened at the sign, the order spirits collect, the witch carries pastries from the counter to the seated guests
## until the session ends on its own, the end card shows and the witch goes home. Flow only: no balance numbers, and
## the stock is derived from today's orders and the recipe book so tuning never breaks it.


func _grant_cafe() -> void:
	for upgrade: BakeryUpgrade in BakeryModifiers.catalog().upgrades:
		if upgrade != null and upgrade.unlocks_cafe_tables:
			UpgradeShop.grant(upgrade.id)
			return
	fail_test("an upgrade in the catalog unlocks the cafe tables")


## Enough of every pastry for today's orders plus plenty for the guests.
func _stock_plenty() -> void:
	for order: CustomerOrder in GameState.current_orders:
		if order != null and order.recipe != null:
			GameState.add_crafted_good(order.recipe.id, order.quantity)
	for recipe: RecipeData in DayCycle.book().recipes:
		if recipe != null and recipe.id != &"":
			GameState.add_crafted_good(recipe.id, 40)


func _open_shop_front() -> ShopFront:
	_grant_cafe()
	_stock_plenty()
	DayCycle.open_shop()
	return await route(&"shop_front") as ShopFront


func test_a_cafe_session_is_played_to_its_end_card_and_back_to_the_bakery() -> void:
	var shop: ShopFront = await _open_shop_front()
	assert_not_null(shop)
	assert_true(shop.has_cafe_tables(), "Open Cafe shows the tables")
	assert_gt(shop.seat_count(), 0, "the tables bring chairs")
	assert_true(shop.can_open(), "Pastry Time done: the shop can open")
	assert_eq(shop.get_sign_text(), shop.closed_sign_text, "closed until the witch opens it")
	var obols_before: int = GameState.obols
	var popularity_before: int = GameState.popularity

	assert_true(shop.open_shop(), "the sign opens the shop")
	assert_true(GameState.shop_session_done_today, "one session a day")
	assert_false(shop.can_open())
	assert_eq(shop.get_sign_text(), shop.open_sign_text)
	var session: CafeSession = shop.get_session()
	assert_gt(session.guests_total(), 0, "guests come with the cafe")
	assert_eq(session.seat_count(), shop.seat_count())

	shop.serve_orders_now()
	for i: int in GameState.current_orders.size():
		assert_true(DayCycle.is_order_collected(i), "order %d was collected at the counter" % i)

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
				assert_ne(shop.held_item_text(), "", "the carried pastry floats above the witch")
				assert_gt(shop.deliver_at(shop.table_of_seat(g.seat)), -1, "served at the guest's table")
				assert_eq(shop.held_item_text(), "", "hands empty after serving")
				served += 1
		shop.step_session(1.0)

	assert_true(session.is_ended(), "the session ends on its own")
	assert_eq(session.end_reason(), CafeSession.EndReason.NATURAL)
	assert_gt(served, 0, "guests were served")
	assert_eq(bubbles_seen, served, "every seated guest showed its order bubble")
	await wait_process_frames(2)
	assert_true(shop.is_end_card_shown(), "the session ends with its card")
	assert_true(session.summary().happy, "nothing failed: happy customers")
	assert_true(shop.get_hud().get_end_card().is_happy_shown(), "the card shows the bonus line")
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
	shop.serve_orders_now()
	shop.step_session(shop.get_session().arrival_interval() * 2.0)
	assert_true(shop.is_session_running())
	var carried: StringName = shop.get_session().stock().keys()[0]
	assert_true(shop.pick_up(carried))

	shop.go_to_kitchen()
	assert_true(shop.get_hud().is_leave_confirm_shown(), "leaving mid-session asks first")
	assert_eq(SceneRouter.current_scene_id, &"shop_front", "nothing happens before the answer")
	shop.leave_now()
	assert_false(shop.is_session_running(), "leaving closes the shop")
	assert_eq(shop.get_session().end_reason(), CafeSession.EndReason.CLOSED)
	assert_eq(shop.held_item_text(), "", "the carried pastry went back to the counter")
	assert_true(shop.is_end_card_shown(), "a closed session shows its card too")
	shop.continue_after_card()
	assert_not_null(await wait_for_scene(&"bakery"), "Continue then goes home")
