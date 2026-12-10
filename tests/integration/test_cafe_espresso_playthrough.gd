extends RoutedTest
## PRD cafe-and-popularity stage 5 (FR-23, FR-26, FR-29, FR-30): a live session with the cafe and the espresso
## machine (and the milk steamer) through the real shop front scene. Guests ask for pastries and drinks; the witch
## carries pastries from the counter and brews each drink at the machine (on the oldest ticket, through the ticket
## rail when several are open), then serves it at the guest's table until the session ends on its own. Flow only:
## the drinks, prices and stock come from the data, nothing is pinned.


func _grant(flag: StringName) -> void:
	for upgrade: BakeryUpgrade in BakeryModifiers.catalog().upgrades:
		if upgrade != null and upgrade.get(flag):
			UpgradeShop.grant(upgrade.id)
			return
	fail_test("an upgrade in the catalog has %s" % flag)


func _stock_plenty() -> void:
	for order: CustomerOrder in GameState.current_orders:
		if order != null and order.recipe != null:
			GameState.add_crafted_good(order.recipe.id, order.quantity)
	for recipe: RecipeData in DayCycle.book().recipes:
		if recipe != null and recipe.id != &"":
			GameState.add_crafted_good(recipe.id, 40)


## [param demo_seen]: the espresso onboarding demo was already seen (the other tests brew without it).
func _open_shop_front(demo_seen: bool = true) -> ShopFront:
	GameState.set_flag(EspressoTourPlan.ESPRESSO_SEEN, demo_seen)
	GameState.set_flag(EspressoTourPlan.MILK_SEEN, demo_seen)
	_grant(&"unlocks_cafe_tables")
	_grant(&"unlocks_espresso_machine")
	_grant(&"unlocks_milk_steamer")
	_stock_plenty()
	# The high tier: every unlocked drink may be ordered, and popularity can still rise.
	Popularity.set_value(DayCycle.bakery_settings().popularity_tier_high_from)
	DayCycle.open_shop()
	return await route(&"shop_front") as ShopFront


## Brews [param drink] in the open overlay through its player API, then presses Done.
func _brew(game: EspressoGame, drink: DrinkData) -> void:
	var settings: BakerySettings = DayCycle.bakery_settings()
	for i: int in drink.shots:
		game.grind()
	assert_true(game.drop_cup_on_machine(), "the grounds go into the portafilter")
	assert_true(game.drop_cup_on_machine(), "the cup goes under the portafilter")
	game.brew()
	game.get_brew().advance(settings.brew_pour_seconds + 0.1)
	assert_true(game.get_brew().is_finished(), "the pour ends by itself")
	if drink.needs_milk:
		var brew: EspressoBrew = game.get_brew()
		var fill_target: float = (settings.milk_fill_target_min + settings.milk_fill_target_max) * 0.5
		game.start_fill()
		brew.advance((fill_target - brew.fill_level()) / settings.milk_fill_per_second)
		game.stop_fill()
		assert_eq(brew.jug(), EspressoBrew.Milk.FILLED, "the jug is filled into the target zone")
		var steam_target: float = (settings.steam_target_min_celsius + settings.steam_target_max_celsius) * 0.5
		game.toggle_steam()
		brew.advance((steam_target - brew.temperature()) / settings.steam_rise_per_second)
		game.toggle_steam()
		assert_eq(brew.jug(), EspressoBrew.Milk.STEAMED, "the milk is steamed inside the target range")
		assert_true(game.drop_jug_on_cup(), "the milk goes onto the espresso")
		game.confirm_art()
	game.done()


func test_a_cafe_session_with_drinks_is_played_to_its_end_card() -> void:
	var shop: ShopFront = await _open_shop_front()
	assert_not_null(shop)
	assert_true(shop.has_espresso_machine(), "the Espresso Machine stands on the counter")
	assert_false(DayCycle.unlocked_drinks().is_empty(), "the machines unlock drinks")
	var popularity_before: int = GameState.popularity
	assert_true(shop.open_shop())
	var session: CafeSession = shop.get_session()
	shop.serve_orders_now()

	var drinks_served: int = 0
	var pastries_served: int = 0
	var rails_seen: int = 0
	for step: int in 4000:
		if session.is_ended():
			break
		shop.seat_guests_now()
		for g: CafeSession.Guest in session.seated_guests():
			if g.state != CafeSession.GuestState.SEATED:
				continue
			for bubble: CafeSession.Bubble in g.open_bubbles(CafeSession.ItemKind.PASTRY):
				assert_true(shop.pick_up(bubble.id))
				assert_gt(shop.deliver_at(shop.table_of_seat(g.seat)), -1)
				pastries_served += 1
		var open: Array[CafeSession.Bubble] = session.open_drink_bubbles()
		if not open.is_empty():
			var oldest: CafeSession.Bubble = open[0]
			var g: CafeSession.Guest = session.guest(oldest.guest_id)
			assert_eq(shop.guest_bubble(g.id).items().size(), g.bubbles.size(), "every item shows in the bubble")
			assert_true(shop.open_espresso(), "empty hands: the machine opens")
			if open.size() > 1:
				assert_true(shop.is_ticket_rail_open(), "several drink bubbles: the ticket rail asks")
				assert_eq(shop.ticket_rail_bubbles(), open, "tickets oldest first")
				assert_eq(shop.get_hud().get_ticket_rail().slots().size(), open.size())
				rails_seen += 1
				assert_true(shop.pick_ticket(0))
			assert_false(shop.is_ticket_rail_open())
			var game: EspressoGame = shop.get_espresso()
			assert_true(game.is_open(), "the mini game opens on the ticket")
			assert_eq(game.ticket_drink_id(), oldest.id, "the ticket is the oldest drink bubble's")
			assert_almost_eq(game.ticket_patience(), oldest.patience_ratio(), 0.001, "its guest's patience clock")
			var drink: DrinkData = DayCycle.drink_menu().find(oldest.id)
			assert_not_null(drink)
			var obols_before: int = GameState.obols
			var log_before: int = GameState.shop_log.size()
			_brew(game, drink)
			assert_false(game.is_open())
			assert_true(session.is_holding(), "Done puts the drink in her hands")
			assert_eq(session.held_item().kind, CafeSession.ItemKind.DRINK)
			assert_ne(shop.held_item_text(), "", "the carried drink floats above the witch")
			# Handed to the ticket guest's own chair: deliver_at may rightly pick a nearer guest with a matching drink (FR-26).
			assert_false(shop.deliver(g.seat).is_empty(), "served at the guest's chair")
			assert_eq(oldest.state, CafeSession.BubbleState.SERVED)
			assert_eq(GameState.obols - obols_before, drink.price, "a drink pays its price, no table bonus")
			assert_eq(GameState.shop_log.size(), log_before + 1)
			var entry: ShopCustomer = GameState.shop_log[GameState.shop_log.size() - 1]
			assert_true(entry.drink and entry.success, "the drink sale is in the shop log")
			assert_eq(entry.pastries_taken(), 0)
			drinks_served += 1
		shop.step_session(1.0)

	assert_true(session.is_ended(), "the session ends on its own")
	assert_eq(session.end_reason(), CafeSession.EndReason.NATURAL)
	assert_gt(drinks_served, 0, "guests ordered drinks and got them")
	assert_eq(session.summary().drinks_served, drinks_served)
	assert_eq(session.summary().bubbles_served, drinks_served + pastries_served)
	assert_eq(session.summary().bubbles_failed, 0)
	gut.p("drinks %d, pastries %d, ticket rails %d" % [drinks_served, pastries_served, rails_seen])
	await wait_process_frames(2)
	assert_true(shop.is_end_card_shown())
	assert_true(session.summary().happy, "nothing failed: happy customers")
	assert_gt(GameState.popularity, popularity_before, "good service raised popularity")
	shop.continue_after_card()
	shop.go_to_kitchen()
	assert_not_null(await wait_for_scene(&"bakery"), "the kitchen door goes home")


func test_several_drink_bubbles_bring_up_the_ticket_rail() -> void:
	var shop: ShopFront = await _open_shop_front()
	assert_true(shop.open_shop())
	var session: CafeSession = shop.get_session()
	shop.serve_orders_now()
	for step: int in 600:
		if session.open_drink_bubbles().size() > 1 or session.is_ended():
			break
		shop.step_session(1.0)
	var open: Array[CafeSession.Bubble] = session.open_drink_bubbles()
	assert_gt(open.size(), 1, "several guests wait for a drink")
	assert_true(shop.open_espresso())
	assert_true(shop.is_ticket_rail_open())
	assert_false(shop.get_espresso().is_open(), "the rail asks first")
	assert_false(shop.open_espresso(), "the machine is busy with the rail")
	shop.close_ticket_rail()
	assert_false(shop.is_ticket_rail_open())
	assert_true(shop.open_espresso())
	assert_true(shop.pick_ticket(open.size() - 1), "any ticket can be picked")
	assert_eq(shop.get_espresso().ticket_drink_id(), open[open.size() - 1].id)
	shop.get_espresso().done()
	assert_false(session.is_holding(), "Done with nothing hands over nothing")
	shop.close_shop()
	assert_true(shop.is_end_card_shown())


## FR-31: the first use of the machine plays the onboarding demo (espresso and milk: the steamer is owned) with the
## whole cafe frozen; it ends by itself on a clean bench, the flags are set and it never plays again.
func test_the_first_espresso_plays_the_onboarding_demo_once_with_the_cafe_frozen() -> void:
	var shop: ShopFront = await _open_shop_front(false)
	assert_true(shop.open_shop())
	var session: CafeSession = shop.get_session()
	shop.serve_orders_now()
	assert_true(shop.open_espresso())
	if shop.is_ticket_rail_open():
		assert_true(shop.pick_ticket(0))
	var game: EspressoGame = shop.get_espresso()
	assert_true(game.is_tour_playing(), "the first use plays the demo")
	assert_true(GameState.get_flag(EspressoTourPlan.ESPRESSO_SEEN) and GameState.get_flag(EspressoTourPlan.MILK_SEEN),
			"both parts count as seen once they start")
	var next_arrival: float = session.time_to_next_arrival()
	Engine.time_scale = 6.0
	await wait_seconds(1.0)
	assert_eq(session.time_to_next_arrival(), next_arrival, "the cafe is frozen while the demo plays")
	var saw_milk: bool = false
	for i: int in 600:
		if not game.is_tour_playing():
			break
		saw_milk = saw_milk or game.get_brew().has_milk()
		await wait_process_frames(2)
	Engine.time_scale = 1.0
	assert_false(game.is_tour_playing(), "the demo ends by itself")
	assert_true(saw_milk, "the demo went all the way to the cappuccino")
	assert_true(game.is_open(), "the overlay stays open for the player")
	assert_eq(game.get_brew().stage(), EspressoBrew.Stage.EMPTY, "a clean cup waits under the grinder")
	assert_eq(game.get_brew().jug(), EspressoBrew.Milk.EMPTY, "and an empty jug")
	game.close_without_drink()
	assert_true(shop.open_espresso())
	if shop.is_ticket_rail_open():
		assert_true(shop.pick_ticket(0))
	assert_false(shop.get_espresso().is_tour_playing(), "the demo plays only once")


func test_skipping_the_demo_counts_as_seen_and_unfreezes_the_cafe() -> void:
	var shop: ShopFront = await _open_shop_front(false)
	assert_true(shop.open_shop())
	shop.serve_orders_now()
	assert_true(shop.open_espresso())
	if shop.is_ticket_rail_open():
		assert_true(shop.pick_ticket(0))
	var game: EspressoGame = shop.get_espresso()
	assert_true(game.is_tour_playing())
	await wait_seconds(0.5)
	game.skip_tour()
	assert_false(game.is_tour_playing())
	assert_eq(game.get_brew().stage(), EspressoBrew.Stage.EMPTY, "Skip leaves a clean bench")
	var session: CafeSession = shop.get_session()
	var next_arrival: float = session.time_to_next_arrival()
	await wait_seconds(0.3)
	if not session.is_ended():
		assert_ne(session.time_to_next_arrival(), next_arrival, "the cafe runs again")
	game.close_without_drink()
	assert_true(shop.open_espresso())
	if shop.is_ticket_rail_open():
		assert_true(shop.pick_ticket(0))
	assert_false(shop.get_espresso().is_tour_playing(), "skipped counts as seen")
