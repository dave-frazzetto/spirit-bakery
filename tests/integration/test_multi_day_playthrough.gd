extends PlaythroughTest
## Four days through every scene, with the onboarding left ON (the final balance sweep, docs/balance/sweep.md): New
## Game -> prologue -> intro -> bakery, then each day: the morning purchases (stars, upgrades) at the real prices ->
## the door -> a dungeon run walked room by room (fights forced won: the flow is under test, not balance) -> the
## spell book (its tab reveals and Obi's recipe tour skipped as a player would click them away) -> a plan filled with
## what the pantry allows -> Pastry Time (each day's bars land on another zone, the jinxed one included; day 3 is
## fast forwarded) -> results
## (the first one routes through the first pastry storyboard) -> the shop front: open at the sign, serve the
## guests from the trays with two hands (jinxed stacks too) until the session ends, the end card, Obi's sleep line ->
## Go to sleep through the moon -> the next morning. Nothing may soft-lock and the money never goes negative.

const DAYS := 4
## The zone each day's bars land on (auto_finish_zone), so every result kind is played.
## The day Pastry Time is fast forwarded from its first bar, and the day the witch leaves the shop mid-session.
const FAST_FORWARD_DAY := 3
const LEAVE_EARLY_DAY := 4
const ZONES: Array[int] = [TimingBarData.Zone.PERFECT, TimingBarData.Zone.JINXED, TimingBarData.Zone.GOOD,
		TimingBarData.Zone.NORMAL]


func after_each() -> void:
	PastryTimeScene.auto_finish_zone = -1
	await super.after_each()


## Clicks away every guided tour running under [param scene] (Obi's spotlight lines).
func _skip_tours(scene: Variant) -> void:
	if not is_instance_valid(scene):
		return
	for node: Node in (scene as Node).find_children("*", "GuidedTour", true, false):
		var tour := node as GuidedTour
		var guard: int = 0
		while tour.is_running() and guard < 20:
			tour.skip()
			guard += 1
			await get_tree().process_frame


## Waits (max ~3 s) until one of [param ids] is current and ready.
func _wait_for_any(ids: Array[StringName]) -> Node:
	for i: int in 240:
		if ids.has(SceneRouter.current_scene_id) and not SceneRouter.is_changing() and is_instance_valid(SceneRouter.current_scene_node) and SceneRouter.current_scene_node.is_node_ready():
			return SceneRouter.current_scene_node
		await get_tree().process_frame
	fail_test("Soft lock: waited for %s but the router stayed on '%s'" % [ids, SceneRouter.current_scene_id])
	return null


## The morning: buys what the Obols allow, a star first, then any upgrade on sale; spends unspent stars round the chart.
func _morning_purchases(day: int) -> Dictionary:
	var bought: Dictionary = {"stars": 0, "upgrades": []}
	var familiar: StringName = &"obi"
	if StarChart.chart_of(familiar) != null:
		while StarChart.can_buy(familiar):
			assert_true(StarChart.buy(familiar))
			bought["stars"] = int(bought["stars"]) + 1
		var chart: StarChartData = StarChart.chart_of(familiar)
		for i: int in 20:
			if StarChart.unspent(familiar) <= 0:
				break
			var spent: bool = false
			for star: StarData in chart.stars:
				if StarChart.can_spend(familiar, star.id) == StarChart.Verdict.OK and StarChart.spend(familiar, star.id):
					spent = true
					break
			if not spent:
				break
	var catalog: UpgradeCatalog = load("res://data/bakery/upgrade_catalog.tres") as UpgradeCatalog
	for upgrade: BakeryUpgrade in UpgradeShop.visible_upgrades(catalog, GameState.bakery_upgrades):
		if UpgradeShop.can_buy(upgrade, GameState.bakery_upgrades, GameState.obols) and UpgradeShop.buy(upgrade.id):
			(bought["upgrades"] as Array).append(String(upgrade.id))
	assert_true(GameState.obols >= 0, "day %d: the Obols never go negative" % day)
	return bought


## Opens the book, lets its reveals and tours finish, plans as many pastries as the pantry allows (dearest recipe
## first). Returns the number of pastries planned.
func _plan(bakery: Node, day: int) -> int:
	var panel: PlanningPanel = bakery.get_node("%PlanningPanel") as PlanningPanel
	var opened: Array[bool] = [false]
	var on_appeared: Callable = func() -> void: opened[0] = true
	panel.appeared.connect(on_appeared)
	bakery.open_table()
	# The book opens, the newly known recipes appear one at a time, then its tab reveal or Obi's tour may follow.
	# Real time: the appearances are tweens, and headless frames are much shorter than a real frame.
	var deadline: int = Time.get_ticks_msec() + 30000
	while Time.get_ticks_msec() < deadline:
		await _skip_tours(bakery)
		if opened[0] and not panel.is_revealing() and not panel.is_revealing_recipes() and not DialogueManager.is_playing():
			break
		await get_tree().process_frame
	panel.appeared.disconnect(on_appeared)
	assert_true(opened[0], "day %d: the book finished opening (tabs %s, tour seen %s, dialogue %s)" % [day,
			BookTabs.visible_tabs(), GameState.get_flag(BookTabs.TOUR_FLAG), DialogueManager.is_playing()])
	await _skip_tours(bakery)
	var rows: Array[RecipeRow] = panel.shown_rows()
	rows.sort_custom(func(a: RecipeRow, b: RecipeRow) -> bool: return a.recipe.walk_in_price > b.recipe.walk_in_price)
	var planned: int = 0
	for row: RecipeRow in rows:
		for n: int in 60:
			if not panel.add_recipe(row.recipe):
				break
			planned += 1
	return planned


## Plays the session: every open pastry bubble is served from a tray (the jinxed tray when that is all that is left),
## two at a time when two guests want something. Returns {served, ended}.
func _serve(shop: ShopFront) -> Dictionary:
	var session: CafeSession = shop.get_session()
	var served: int = 0
	for step: int in 2000:
		await _skip_tours(shop)
		if session.is_ended():
			break
		shop.seat_guests_now()
		var targets: Array[Array] = []
		for g: CafeSession.Guest in session.seated_guests():
			if g.state != CafeSession.GuestState.SEATED:
				continue
			for bubble: CafeSession.Bubble in g.open_bubbles(CafeSession.ItemKind.PASTRY):
				if targets.size() < CafeSession.HANDS:
					var stock: Dictionary = session.stock()
					var plain: bool = int(stock.get(bubble.id, 0)) > 0
					if shop.pick_up(bubble.id, not plain):
						targets.append([g, bubble])
		for target: Array in targets:
			var g: CafeSession.Guest = target[0]
			if shop.deliver_at(shop.table_of_seat(g.seat)) >= 0:
				served += 1
		# Anything nobody took goes back to its tray.
		while not shop.held_item_names().is_empty() and shop.put_back():
			pass
		shop.step_session(1.0)
	return {"served": served, "ended": session.is_ended()}


func test_four_days_through_every_scene_with_the_onboarding_on() -> void:
	var menu: Node = await route(&"main_menu")
	press(menu, "NewGameButton")
	assert_true(await pass_prologue(), "New Game -> prologue -> intro")
	var bakery: Node = await wait_for_scene(&"bakery")
	assert_not_null(bakery)
	var log_lines: Array[String] = []
	for day: int in range(1, DAYS + 1):
		assert_eq(GameState.day, day, "day %d starts" % day)
		await _skip_tours(bakery)
		var bought: Dictionary = _morning_purchases(day)
		var obols_morning: int = GameState.obols

		# The door: a run walked to its end (every perk used, forced wins).
		var dungeon: DungeonRun = await enter_dungeon(bakery, day)
		assert_not_null(dungeon, "day %d: the door opens" % day)
		var paths: Array = dungeon.get_run().map.enumerate_paths()
		var brought: Dictionary[StringName, int] = await walk_path(dungeon, paths[day % paths.size()])
		bakery = await _wait_for_any([&"bakery"])
		assert_not_null(bakery, "day %d: the run ends at home" % day)
		assert_true(GameState.door_used_today, "day %d: one expedition a day" % day)

		# The spell book and tonight's plan.
		var planned: int = await _plan(bakery, day)
		var panel: PlanningPanel = bakery.get_node("%PlanningPanel") as PlanningPanel
		var tabs: Array[StringName] = BookTabs.visible_tabs()
		var baked: int = 0
		if planned > 0:
			assert_true(panel.is_pastry_time_enabled(), "day %d: Start baking with a plan" % day)
			if day == FAST_FORWARD_DAY:
				# Fast forward from the first bar: every bar left bakes as normal.
				panel.press_pastry_time()
				var pastry: PastryTimeScene = await wait_for_scene(&"pastry_time") as PastryTimeScene
				assert_not_null(pastry, "day %d: Pastry Time opens" % day)
				pastry.skip_to_bars()
				await wait_process_frames(2)
				pastry.fast_forward()
			else:
				PastryTimeScene.auto_finish_zone = ZONES[(day - 1) % ZONES.size()]
				panel.press_pastry_time()
			var results: ShiftResultsScene = await wait_for_scene(&"shift_results") as ShiftResultsScene
			assert_not_null(results, "day %d: the bars end on the results screen" % day)
			PastryTimeScene.auto_finish_zone = -1
			for line: YieldLine in results.get_result().lines:
				baked += line.total()
			await wait_process_frames(2)
			results.skip_reveal()
			results.press_continue()
			var next: Node = await _wait_for_any([&"bakery", &"first_pastry_story"])
			if next is FirstPastryStory:
				(next as FirstPastryStory).skip()
				next = await _wait_for_any([&"bakery"])
			bakery = next
			assert_true(GameState.shift_locked, "day %d: the cauldron is cold" % day)
		else:
			panel.close()

		# The shop front: one live session when there is something to sell.
		var shop_line: String = "no shop"
		if DayCycle.shop_available():
			bakery.open_shop_front()
			var shop: ShopFront = await _wait_for_any([&"shop_front"]) as ShopFront
			assert_not_null(shop, "day %d: the shop front opens" % day)
			await wait_process_frames(2)
			await _skip_tours(shop)
			if shop.can_open():
				assert_true(shop.open_shop(), "day %d: the sign opens the shop" % day)
				if day == LEAVE_EARLY_DAY:
					# Leave through the kitchen door mid-session: a confirm, then the shop closes with its card.
					shop.step_session(10.0)
					shop.go_to_kitchen()
					assert_true(shop.get_hud().is_leave_confirm_shown(), "day %d: leaving mid-session asks first" % day)
					shop.leave_now()
					await wait_process_frames(2)
				var outcome: Dictionary = await _serve(shop)
				assert_true(bool(outcome["ended"]), "day %d: the session ends (served out, the clock or closed)" % day)
				await wait_process_frames(2)
				assert_true(shop.is_end_card_shown(), "day %d: the end card shows" % day)
				shop_line = "served %d, end %s" % [int(outcome["served"]),
						CafeSession.EndReason.keys()[shop.get_session().end_reason()]]
				shop.continue_after_card()
				await wait_process_frames(2)
				await _skip_tours(SceneRouter.current_scene_node)
			if SceneRouter.current_scene_id == &"shop_front":
				(SceneRouter.current_scene_node as ShopFront).go_to_kitchen()
			bakery = await _wait_for_any([&"bakery"])

		# Go to sleep through the moon.
		var hud: DayHud = bakery.day_hud()
		var summary: DaySummary = hud.sleep_button().go_to_sleep()
		assert_not_null(summary, "day %d: the moon ends the day" % day)
		bakery = await _wait_for_any([&"bakery"])
		assert_not_null(bakery)
		await wait_process_frames(2)
		if bakery.summary_popup().visible:
			bakery.summary_popup().hide()
			GameState.last_day_summary = null
		assert_true(GameState.obols >= 0, "day %d: the Obols never go negative" % day)
		log_lines.append("day %d: bought %s; brought %d units; tabs %s; planned %d, baked %d; shop: %s; Obols %d -> %d; popularity %d"
				% [day, bought, _units(brought), tabs, planned, baked, shop_line, obols_morning, GameState.obols,
				GameState.popularity])
	assert_eq(GameState.day, DAYS + 1, "four days were played")
	for line: String in log_lines:
		gut.p(line)


static func _units(bundle: Dictionary[StringName, int]) -> int:
	var total: int = 0
	for id: StringName in bundle:
		total += bundle[id]
	return total
