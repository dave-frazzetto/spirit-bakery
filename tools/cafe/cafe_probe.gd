extends Node
## Screenshot probe for the shop front's trays, two hands and shift clock (tools/web_shots, runs invisibly in a web
## build): the counter's trays before opening (a jinxed tray among them), the shop open with the clock, both hands
## full beside the witch, the clock's last seconds, the serve tour's clock step and the time-up end card.
##   tools/web_shots/build.sh . <out>
##   node tools/web_shots/run.mjs <out> tools/cafe/cafe_probe.gd <png prefix> 1920x1080 [?touch=1]

var host: Node


func _seconds(s: float) -> void:
	await get_tree().create_timer(s).timeout


func run() -> void:
	GameState.start_new_game()
	GameState.set_flag(&"intro_seen")
	for beat: StoryBeat in StoryBeatLibrary.load_beats():
		if beat != null and beat.once == StoryBeat.OnceScope.SAVE and beat.once_per == &"":
			GameState.set_flag(beat.get_once_flag())
	GameState.set_flag(ShopOnboarding.OPEN_FLAG)
	GameState.set_flag(ShopOnboarding.SLEEP_FLAG)
	var counts: Array[int] = [6, 3, 2, 4, 1]
	var i: int = 0
	for recipe: RecipeData in DayCycle.book().recipes:
		if recipe != null and recipe.id != &"" and i < counts.size():
			GameState.add_crafted_good(recipe.id, counts[i])
			i += 1
	GameState.add_jinxed_good(&"frog_eye_tart", 2)
	# Enough guests that some are still coming when the clock nears zero (the default few are all served or gone by
	# then, and the session ends on its own before the last-seconds shot).
	var settings: BakerySettings = (load("res://data/bakery/bakery_settings.tres") as BakerySettings).duplicate()
	settings.customers_per_session_base = 40
	settings.customers_per_session_max = 40
	DayCycle.bakery_settings_override = settings
	DayCycle.open_shop()
	SceneRouter.goto(&"shop_front")
	var shop: ShopFront = null
	for f: int in 300:
		await get_tree().process_frame
		shop = SceneRouter.current_scene_node as ShopFront
		if shop != null and shop.is_node_ready() and not SceneRouter.is_changing():
			break
	var witch: WorldWitch = shop.get_witch()
	var trays: Array[PastryTray] = shop.get_trays()
	var last: PastryTray = trays[trays.size() - 1]
	witch.global_position = Vector3(last.global_position.x + 0.4, witch.global_position.y, last.global_position.z + 1.0)
	await _seconds(1.0)
	await host.shot("0_trays_closed")
	shop.open_shop()
	await _seconds(0.5)
	# The serve tour stops at the first seated guest; step through it to its clock line.
	shop.seat_guests_now()
	for f: int in 120:
		await get_tree().process_frame
		if shop.get_node("%GuidedTour").is_running():
			break
	var tour: GuidedTour = shop.get_node("%GuidedTour")
	await _seconds(0.6)
	await host.shot("1_tour_bubble")
	for step: int in 3:
		tour.advance()
		await _seconds(0.6)
	await host.shot("2_tour_clock")
	while tour.is_running():
		tour.skip()
		await get_tree().process_frame
	var session: CafeSession = shop.get_session()
	var first: StringName = session.stock().keys()[0]
	shop.pick_up(first)
	shop.pick_up(&"frog_eye_tart", true)
	await _seconds(0.6)
	await host.shot("3_two_hands")
	shop.step_session(session.time_left() - 12.0)
	await _seconds(0.3)
	await host.shot("4_clock_last_seconds")
	shop.step_session(15.0)
	await _seconds(0.8)
	await host.shot("5_time_up_card")
	DayCycle.reset_overrides()
