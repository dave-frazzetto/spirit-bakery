extends Node
## Screenshot probe for the Go to sleep onboarding (tools/web_shots, runs invisibly in a web build): the first cafe
## session's end card, Obi's sleep line right after it, then a later day in the bakery and in the shop front where the
## day is spent and the player idles: the moon's quiet ring. The idle threshold is shortened through a settings
## override so the probe need not wait the real 20 s.
##   tools/web_shots/build.sh . <out>
##   node tools/web_shots/run.mjs <out> tools/cafe/sleep_hint_probe.gd <png prefix> 1920x1080 [?touch=1]

var host: Node


func _seconds(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _wait_scene() -> Node:
	var node: Node = null
	for f: int in 400:
		await get_tree().process_frame
		node = SceneRouter.current_scene_node
		if node != null and node.is_node_ready() and not SceneRouter.is_changing():
			break
	return node


func _fresh_spent_day() -> void:
	GameState.start_new_game()
	GameState.set_flag(&"intro_seen")
	for beat: StoryBeat in StoryBeatLibrary.load_beats():
		if beat != null and beat.once == StoryBeat.OnceScope.SAVE and beat.once_per == &"":
			GameState.set_flag(beat.get_once_flag())
	GameState.set_flag(BookTabs.TOUR_FLAG)
	GameState.set_flag(&"bakery_nudge_seen")
	GameState.set_flag(ShopOnboarding.OPEN_FLAG)
	GameState.set_flag(ShopOnboarding.SERVE_FLAG)
	GameState.door_used_today = true
	GameState.shift_locked = true
	GameState.last_day_summary = null


func run() -> void:
	var settings: BakerySettings = (load("res://data/bakery/bakery_settings.tres") as BakerySettings).duplicate()
	settings.sleep_hint_idle_seconds = 2.0
	settings.cafe_shift_seconds = 20.0
	DayCycle.bakery_settings_override = settings
	# The first session: its end card, then Obi's line pointing at the moon.
	_fresh_spent_day()
	for recipe: RecipeData in DayCycle.book().recipes:
		if recipe != null and recipe.id != &"":
			GameState.add_crafted_good(recipe.id, 2)
			break
	DayCycle.open_shop()
	SceneRouter.goto(&"shop_front")
	var shop: ShopFront = await _wait_scene() as ShopFront
	await _seconds(0.8)
	shop.open_shop()
	shop.step_session(60.0)
	await _seconds(1.0)
	await host.shot("0_first_end_card")
	shop.continue_after_card()
	var tour: GuidedTour = shop.get_node("%GuidedTour")
	for f: int in 120:
		await get_tree().process_frame
		if tour.is_running():
			break
	await _seconds(0.8)
	await host.shot("1_first_sleep_line")
	tour.skip()
	# A later day: nothing is said, the moon lights its ring after the idle threshold.
	_fresh_spent_day()
	GameState.day = 3
	GameState.set_flag(ShopOnboarding.SLEEP_FLAG)
	DayCycle.open_shop()
	DayCycle.begin_shop_session()
	SceneRouter.goto(&"bakery")
	await _wait_scene()
	await _seconds(0.5)
	await host.shot("2_bakery_spent_not_idle_yet")
	await _seconds(2.5)
	await host.shot("3_bakery_idle_ring")
	SceneRouter.goto(&"shop_front")
	await _wait_scene()
	await _seconds(3.0)
	await host.shot("4_shop_idle_ring")
	DayCycle.reset_overrides()
