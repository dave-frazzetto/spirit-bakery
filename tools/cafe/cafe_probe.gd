extends Node
## Screenshot probe for the cafe shift (tools/web_shots, runs invisibly in a web build): the trays before opening (a
## jinxed one among them), Obi's serving line, a full room with the counter's line, Obi's counter line, both hands full,
## a counter sale, a counter guest with nothing left to buy, the hurry once the tables are empty and the end card.
##   tools/web_shots/build.sh . <out>
##   node tools/web_shots/run.mjs <out> tools/cafe/cafe_probe.gd <png prefix> 1920x1080 [?touch=1]

var host: Node
var shop: ShopFront


func _seconds(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _place_witch(at: Vector3) -> void:
	shop.get_witch().global_position = Vector3(at.x, shop.get_witch().global_position.y, at.z)


## Waits (at most [param seconds]) until [param done] says true.
func _until(done: Callable, seconds: float) -> void:
	var end: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while not done.call() and Time.get_ticks_msec() < end:
		await get_tree().process_frame


## Opens a shop with [param per_recipe] of the first five pastries at full popularity, [param tarts] more toad eye tarts
## and [param jinxed_tarts] jinxed ones.
func _visit(per_recipe: Array[int], tarts: int, jinxed_tarts: int) -> void:
	GameState.start_new_game()
	GameState.set_flag(&"intro_seen")
	for beat: StoryBeat in StoryBeatLibrary.load_beats():
		if beat != null and beat.once == StoryBeat.OnceScope.SAVE and beat.once_per == &"":
			GameState.set_flag(beat.get_once_flag())
	GameState.set_flag(ShopOnboarding.OPEN_FLAG)
	GameState.set_flag(ShopOnboarding.SLEEP_FLAG)
	Popularity.set_value(DayCycle.bakery_settings().popularity_max)
	var i: int = 0
	for recipe: RecipeData in DayCycle.book().recipes:
		if recipe != null and recipe.id != &"" and i < per_recipe.size():
			GameState.add_crafted_good(recipe.id, per_recipe[i])
			i += 1
	GameState.add_crafted_good(&"toad_eye_tart", tarts)
	GameState.add_jinxed_good(&"toad_eye_tart", jinxed_tarts)
	for upgrade: BakeryUpgrade in BakeryModifiers.catalog().upgrades:
		if upgrade != null and upgrade.unlocks_espresso_machine:
			UpgradeShop.grant(upgrade.id)
	DayCycle.open_shop()
	SceneRouter.goto(&"shop_front")
	shop = null
	for f: int in 300:
		await get_tree().process_frame
		shop = SceneRouter.current_scene_node as ShopFront
		if shop != null and shop.is_node_ready() and not SceneRouter.is_changing():
			break


## Serves every table order at once through the rules.
func _serve_all_tables() -> void:
	shop.seat_guests_now()
	var session: CafeSession = shop.get_session()
	for g: CafeSession.Guest in session.seated_guests():
		for bubble: CafeSession.Bubble in g.bubbles:
			if bubble.state != CafeSession.BubbleState.OPEN:
				continue
			if bubble.kind == CafeSession.ItemKind.DRINK:
				shop._handle(session.hold_item(CafeSession.ItemKind.DRINK, bubble.id))
			else:
				shop.pick_up(bubble.id, session.stock_of(bubble.id) == 0)
			shop.deliver(g.seat)


func run() -> void:
	await _visit([6, 3, 6, 4, 3], 0, 2)
	_place_witch(Vector3(-4.0, 0, 0.0))
	await _seconds(1.0)
	await host.shot("0_trays_closed")
	shop.open_shop()
	var tour: GuidedTour = shop.get_node("%GuidedTour")
	await _until(func() -> bool: return tour.is_running(), 12.0)
	await _seconds(0.6)
	await host.shot("1_tour_serving")
	while tour.is_running():
		tour.skip()
		await get_tree().process_frame
	await _until(func() -> bool: return tour.is_running(), 12.0)
	await _seconds(0.6)
	await host.shot("2_tour_counter")
	while tour.is_running():
		tour.skip()
		await get_tree().process_frame
	var session: CafeSession = shop.get_session()
	var sold: Callable = func() -> bool: return session.summary().counter_sold >= 4
	_place_witch(Vector3(-2.4, 0, 0.3))
	shop.pick_up(&"toad_eye_tart", true)
	shop.pick_up(session.stock().keys()[0])
	await _until(sold, 40.0)
	await _seconds(0.35)
	await host.shot("3_counter_sale_two_hands")
	await _until(func() -> bool: return session.counter_line().size() >= 3, 20.0)
	await _seconds(1.5)
	_place_witch(Vector3(-0.4, 0, 1.2))
	await _seconds(0.6)
	await host.shot("4_full_room_and_line")
	shop.put_back()
	shop.put_back()
	_serve_all_tables()
	await _until(func() -> bool: return session.is_last_call() or session.is_ended(), 20.0)
	await _seconds(1.6)
	await host.shot("5_last_call")
	await _until(func() -> bool: return shop.is_end_card_shown(), 40.0)
	await _seconds(0.8)
	await host.shot("6_end_card")

	# One kind, mostly jinxed: the tables reserve the plain ones, the counter's guests leave without buying.
	await _visit([], 2, 6)
	GameState.set_flag(ShopOnboarding.SERVE_FLAG)
	GameState.set_flag(ShopOnboarding.COUNTER_FLAG)
	_place_witch(Vector3(-3.0, 0, 0.3))
	await _seconds(0.8)
	shop.open_shop()
	var poor: CafeSession = shop.get_session()
	await _until(func() -> bool: return poor.summary().counter_unsold >= 1, 60.0)
	await _seconds(0.4)
	await host.shot("7_nothing_left")
	shop.close_shop()
	await _seconds(0.6)
	await host.shot("8_end_card_unsold")
	shop.continue_after_card()
	DayCycle.sleep()
	SceneRouter.goto(&"bakery")
	await _seconds(2.5)
	await host.shot("9_morning")
