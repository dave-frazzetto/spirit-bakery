extends RoutedTest
## Soak test of the live cafe (PRD cafe-and-popularity): the real shop front scene, Open Cafe and the Espresso
## Machine owned, high popularity for many guests, then for several seeds a long string of random player actions
## (the scene test API, the interact key at every spot, F fast forward, Esc, the counter tray, the espresso overlay,
## the end card, the sleep moon, leaving) with real frames between them, so walks, tweens, bubble fades, coin bursts
## and frees actually run. It checks no rule, only that playing never raises a runtime error: GUT fails the test on
## any engine or script error ("failure_error_types"), and the console log can be grepped for "SCRIPT ERROR".

## Seeds picked for coverage (Close shop, the tray, held pastries and drinks, the
## espresso overlay, the pause menu, the leave confirm, the end card).
const SEEDS: Array[int] = [4, 9]
## Random actions per seed.
const STEPS: int = 200
## Longer soaks: the environment variable SOAK_SEEDS=N plays seeds 1..N instead of [constant SEEDS], SOAK_STEPS=N
## sets the actions per seed.
const SEEDS_ENV := "SOAK_SEEDS"
const STEPS_ENV := "SOAK_STEPS"

var _rng := RandomNumberGenerator.new()
## What one seed reached (printed, so a soak's coverage can be read from the log).
var _seen: Dictionary[String, int] = {}


static func _seeds() -> Array[int]:
	var n: int = OS.get_environment(SEEDS_ENV).to_int()
	if n <= 0:
		return SEEDS
	var out: Array[int] = []
	for i: int in n:
		out.append(i + 1)
	return out


static func _steps() -> int:
	var n: int = OS.get_environment(STEPS_ENV).to_int()
	return n if n > 0 else STEPS


func _note(shop: ShopFront) -> void:
	var session: CafeSession = shop.get_session()
	var flags: Dictionary[String, bool] = {
		"running": shop.is_session_running(), "tray": shop.is_tray_open(), "espresso": shop.is_espresso_open(),
		"confirm": shop.get_hud().is_leave_confirm_shown(), "end_card": shop.is_end_card_shown(),
		"holding_pastry": session != null and session.is_holding()
				and session.held_item().kind == CafeSession.ItemKind.PASTRY,
		"holding_drink": session != null and session.is_holding()
				and session.held_item().kind == CafeSession.ItemKind.DRINK,
		"queue": session != null and not session.queue().is_empty(),
		"menu": GameMenu.is_open(),
	}
	for key: String in flags:
		if flags[key]:
			_seen[key] = _seen.get(key, 0) + 1


func after_each() -> void:
	Engine.time_scale = 1.0
	InputMode.set_touch(false)
	if GameMenu.is_open():
		GameMenu.close()
	get_tree().paused = false
	Input.action_release(&"interact")
	for action: StringName in [&"move_left", &"move_right", &"move_up", &"move_down"]:
		Input.action_release(action)
	await super.after_each()


func _grant_cafe_and_espresso(espresso: bool = true) -> void:
	for upgrade: BakeryUpgrade in BakeryModifiers.catalog().upgrades:
		if upgrade != null and (upgrade.unlocks_cafe_tables or (espresso and upgrade.unlocks_espresso_machine)):
			UpgradeShop.grant(upgrade.id)


func _stock(per_recipe: int) -> void:
	for order: CustomerOrder in GameState.current_orders:
		if order != null and order.recipe != null and _rng.randf() < 0.8:
			GameState.add_crafted_good(order.recipe.id, order.quantity)
	for recipe: RecipeData in DayCycle.book().recipes:
		if recipe != null and recipe.id != &"" and per_recipe > 0:
			GameState.add_crafted_good(recipe.id, _rng.randi_range(0, per_recipe))


func _shop() -> ShopFront:
	if SceneRouter.current_scene_id != &"shop_front" or SceneRouter.is_changing():
		return null
	var node: Node = SceneRouter.current_scene_node
	return node as ShopFront if is_instance_valid(node) and not node.is_queued_for_deletion() else null


func _frames(n: int) -> void:
	for i: int in n:
		if _rng.randf() < 0.3:
			await get_tree().physics_frame
		else:
			await get_tree().process_frame


func _press_interact() -> void:
	Input.action_press(&"interact")
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_release(&"interact")


func _key(keycode: Key) -> void:
	var down := InputEventKey.new()
	down.physical_keycode = keycode
	down.keycode = keycode
	down.pressed = true
	Input.parse_input_event(down)
	await get_tree().process_frame
	var up := down.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)


func _cancel() -> void:
	var ev := InputEventAction.new()
	ev.action = &"ui_cancel"
	ev.pressed = true
	Input.parse_input_event(ev)
	await get_tree().process_frame
	var up := InputEventAction.new()
	up.action = &"ui_cancel"
	up.pressed = false
	Input.parse_input_event(up)


## Puts the witch at a random spot of the room (sign, counter tray, espresso machine, a table, the door, anywhere).
func _teleport(shop: ShopFront) -> void:
	var spots: Array[Vector3] = []
	for spot_name: String in ["SignSpot", "TraySpot", "EspressoSpot", "WitchSpawn", "CounterSpot", "SeatQueueSpot"]:
		var n: Node3D = shop.get_node_or_null("%" + spot_name) as Node3D
		if n != null:
			spots.append(n.global_position)
	for table: CafeTable in shop.get_tables():
		spots.append(table.global_position + Vector3(_rng.randf_range(-1.0, 1.0), 0, _rng.randf_range(-1.0, 1.0)))
	if _rng.randf() < 0.2:
		spots.append(shop.get_door().global_position + Vector3(0, 0, 0.8))
	var at: Vector3 = spots[_rng.randi_range(0, spots.size() - 1)]
	shop.get_witch().global_position = Vector3(at.x, shop.get_witch().global_position.y, at.z)


func _walk(frames: int) -> void:
	var moves: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down"]
	var action: StringName = moves[_rng.randi_range(0, moves.size() - 1)]
	Input.action_press(action)
	await _frames(frames)
	Input.action_release(action)


func _random_item(shop: ShopFront) -> StringName:
	var session: CafeSession = shop.get_session()
	if session != null and _rng.randf() < 0.85:
		# Mostly what a seated guest wants, sometimes any pastry on the counter, rarely nonsense.
		for g: CafeSession.Guest in session.seated_guests():
			var open: Array[CafeSession.Bubble] = g.open_bubbles(CafeSession.ItemKind.PASTRY)
			if not open.is_empty() and _rng.randf() < 0.7:
				return open[0].id
		var ids: Array = session.stock().keys()
		if not ids.is_empty():
			return ids[_rng.randi_range(0, ids.size() - 1)]
	return &"no_such_pastry"


func _espresso_action(shop: ShopFront) -> void:
	var game: EspressoGame = shop.get_espresso()
	match _rng.randi_range(0, 8):
		0:
			game.take_cup()
		1, 2:
			game.grind()
		3, 4:
			game.drop_cup_on_machine()
		5:
			game.brew()
			await _frames(_rng.randi_range(1, 60))
		6:
			game.done()
		7:
			game.drop_cup_in_trash()
		8:
			game.toggle_ticket_zoom()


## A whole espresso from the machine: cup, one or two grinds, into the machine, under it, Brew, wait, Done (the drink
## goes into the witch's hands; guests refuse it in stage 3, the counter or the machine pours it away).
func _brew_espresso(shop: ShopFront) -> void:
	if not shop.open_espresso() and not shop.is_espresso_open():
		return
	var game: EspressoGame = shop.get_espresso()
	game.take_cup()
	for i: int in _rng.randi_range(1, 3):
		game.grind()
		await _frames(_rng.randi_range(0, 3))
	game.drop_cup_on_machine()
	await _frames(_rng.randi_range(0, 3))
	game.drop_cup_on_machine()
	game.brew()
	for i: int in 600:
		if not shop.is_inside_tree() or not game.is_open() or game.get_brew() == null or game.get_brew().is_finished():
			break
		await get_tree().process_frame
	if _rng.randf() < 0.85:
		game.done()


## Serves a seated guest the right pastry at its table (sometimes walks a bit first so the bubbles move on).
func _serve_someone(shop: ShopFront) -> void:
	var session: CafeSession = shop.get_session()
	if session == null or not shop.is_session_running():
		return
	for g: CafeSession.Guest in session.seated_guests():
		if g.state != CafeSession.GuestState.SEATED or g.walking:
			continue
		var open: Array[CafeSession.Bubble] = g.open_bubbles(CafeSession.ItemKind.PASTRY)
		if open.is_empty():
			continue
		if session.is_holding():
			shop.put_back()
		if not shop.pick_up(open[0].id):
			return
		await _frames(_rng.randi_range(0, 20))
		shop = _shop()
		if shop == null or not shop.is_session_running():
			return
		var table: CafeTable = shop.table_of_seat(g.seat)
		if _rng.randf() < 0.5 and table != null:
			# Through the interact key at the table, like the player.
			shop.get_witch().global_position = Vector3(table.global_position.x, shop.get_witch().global_position.y,
					table.global_position.z + 0.6)
			await _press_interact()
		else:
			shop.deliver_at(table)
		return


func _one_action(shop: ShopFront) -> void:
	var session: CafeSession = shop.get_session()
	var r: int = _rng.randi_range(0, 37)
	match r:
		0, 1:
			shop.open_shop()
		2:
			shop.serve_orders_now()
		3:
			shop.fast_forward()
		4:
			await _key(KEY_F)
		5, 6:
			shop.step_session(_rng.randf_range(0.1, 12.0), _rng.randf_range(0.05, 1.0))
		7, 8, 9:
			shop.pick_up(_random_item(shop))
		10, 11, 12:
			var tables: Array[CafeTable] = shop.get_tables()
			if not tables.is_empty():
				shop.deliver_at(tables[_rng.randi_range(0, tables.size() - 1)])
		13:
			if session != null and _rng.randf() < 0.5:
				# Deliver straight to a seated guest's chair (the matching one most of the time).
				for g: CafeSession.Guest in session.seated_guests():
					shop.deliver(g.seat)
					break
			else:
				shop.deliver(_rng.randi_range(-2, shop.seat_count() + 2))
		14:
			shop.put_back()
		15:
			if _rng.randf() < 0.04:
				shop.close_shop()
		16:
			if _rng.randf() < 0.1:
				shop.go_to_kitchen()
		17:
			if shop.get_hud().is_leave_confirm_shown():
				if _rng.randf() < 0.1:
					shop.leave_now()
				else:
					shop.get_hud().hide_leave_confirm()
		18:
			if shop.is_end_card_shown():
				shop.continue_after_card()
		19, 20, 21:
			_teleport(shop)
			await _frames(_rng.randi_range(0, 3))
			await _press_interact()
		22:
			await _walk(_rng.randi_range(2, 30))
		23:
			await _cancel()
		24:
			shop.open_tray()
			await _frames(_rng.randi_range(0, 4))
			var slots: Array[TraySlot] = shop.get_hud().get_tray().slots()
			if shop.is_tray_open() and not slots.is_empty() and _rng.randf() < 0.7:
				slots[_rng.randi_range(0, slots.size() - 1)].pressed.emit()
		25:
			shop.open_espresso()
		26, 27:
			if shop.is_espresso_open():
				await _espresso_action(shop)
		28:
			if shop.is_espresso_open() and _rng.randf() < 0.3:
				shop.get_espresso().close_without_drink()
		29:
			if not shop.is_session_running() and _rng.randf() < 0.1:
				shop.get_hud().get_day_hud().sleep_button().pressed.emit()
		30:
			# Esc opens the pause menu when nothing else used it; it stays up for a while, then Esc closes it.
			if GameMenu.is_open():
				await _cancel()
		31:
			if is_instance_valid(shop) and _rng.randf() < 0.02:
				shop.get_hud().get_close_shop_button().pressed.emit()
		32, 33, 34:
			await _serve_someone(shop)
		35, 36:
			await _brew_espresso(shop)
		37:
			await _frames(_rng.randi_range(10, 120))


func _soak(seed_value: int) -> void:
	_rng.seed = seed_value
	Popularity.set_value(_rng.randi_range(60, 100))
	_grant_cafe_and_espresso()
	# Half the seeds meet the espresso onboarding demo on their first brew (the random clicks land on it).
	var demo_seen: bool = _rng.randf() < 0.5
	GameState.set_flag(EspressoTourPlan.ESPRESSO_SEEN, demo_seen)
	GameState.set_flag(EspressoTourPlan.MILK_SEEN, demo_seen)
	_stock([0, 1, 2, 4, 10, 30][_rng.randi_range(0, 5)])
	DayCycle.open_shop()
	Engine.time_scale = [1.0, 2.0, 4.0, 8.0][_rng.randi_range(0, 3)]
	# Some seeds play in touch mode (phones and tablets: the interact button names the action).
	InputMode.set_touch(_rng.randf() < 0.25)
	var shop: ShopFront = await route(&"shop_front") as ShopFront
	assert_not_null(shop)
	if shop == null:
		return
	if _rng.randf() < 0.9:
		shop.open_shop()
	_seen.clear()
	var session: CafeSession = null
	for step: int in _steps():
		shop = _shop()
		if shop == null:
			_seen["left_to_" + String(SceneRouter.current_scene_id)] = step
			break
		_note(shop)
		if shop.get_session() != null:
			session = shop.get_session()
		if GameMenu.is_open():
			await _frames(_rng.randi_range(1, 20))
			if _rng.randf() < 0.6:
				await _cancel()
			continue
		await _one_action(shop)
		await _frames(_rng.randi_range(0, 8))
	if session != null:
		var summary: CafeSession.Summary = session.summary()
		_seen["orders_filled"] = summary.orders_filled
		_seen["orders_failed"] = summary.orders_failed
		_seen["bubbles_served"] = summary.bubbles_served
		_seen["bubbles_failed"] = summary.bubbles_failed
		_seen["guests"] = session.guests_total()
		_seen["ended_closed"] = int(session.end_reason() == CafeSession.EndReason.CLOSED) if session.is_ended() else -1
	gut.p("seed %d reached %s" % [seed_value, _seen])
	# Whatever was left in flight (walks, fades, coins, a pending scene switch) plays out.
	if GameMenu.is_open():
		GameMenu.close()
	await _frames(90)
	shop = _shop()
	if shop != null:
		if shop.is_end_card_shown():
			shop.continue_after_card()
		shop.close_shop()
		await _frames(30)
		if shop.is_end_card_shown():
			shop.continue_after_card()
		shop.go_to_kitchen()
		shop.leave_now()
		await _frames(60)


func test_random_play_raises_no_runtime_error(seed_value: int = use_parameters(_seeds())) -> void:
	gut.p("soak seed %d" % seed_value)
	await _soak(seed_value)
	assert_true(true, "seed %d played through" % seed_value)


## The shortest path to the freed bubble error: one guest served right, then real frames while it walks out (its
## bubble fades and frees itself before the spirit is gone).
func test_one_served_guest_walking_out_raises_no_runtime_error() -> void:
	_rng.seed = 7
	Popularity.set_value(100)
	_grant_cafe_and_espresso()
	for recipe: RecipeData in DayCycle.book().recipes:
		if recipe != null and recipe.id != &"":
			GameState.add_crafted_good(recipe.id, 20)
	for order: CustomerOrder in GameState.current_orders:
		if order != null and order.recipe != null:
			GameState.add_crafted_good(order.recipe.id, order.quantity)
	DayCycle.open_shop()
	var shop: ShopFront = await route(&"shop_front") as ShopFront
	assert_true(shop.open_shop())
	shop.serve_orders_now()
	var session: CafeSession = shop.get_session()
	var served: bool = false
	for step: int in 400:
		shop.seat_guests_now()  # step_session runs no frames: the guests would never reach their chairs
		for g: CafeSession.Guest in session.seated_guests():
			var open: Array[CafeSession.Bubble] = g.open_bubbles(CafeSession.ItemKind.PASTRY)
			if g.state == CafeSession.GuestState.SEATED and not open.is_empty() and shop.pick_up(open[0].id):
				served = shop.deliver_at(shop.table_of_seat(g.seat)) >= 0
				break
		if served:
			break
		shop.step_session(0.5)
	assert_true(served, "a guest was served")
	Engine.time_scale = 4.0
	# Real frames: the guest eats, leaves, its bubble fades out while it walks to the door.
	for i: int in 600:
		await get_tree().process_frame
	assert_true(true)


## The other path to the freed bubble error: one pastry and no orders, so the first guest sits and the next is turned
## away; its "Nothing for me today" bubble fades and frees itself while the spirit still walks out.
func test_turned_away_guest_raises_no_runtime_error() -> void:
	Popularity.set_value(100)
	_grant_cafe_and_espresso(false)  # drinks never run out: without them the second guest has nothing to order
	GameState.current_orders = []
	var recipe: RecipeData = null
	for r: RecipeData in DayCycle.book().recipes:
		if r != null and r.id != &"":
			recipe = r
			break
	GameState.add_crafted_good(recipe.id, 1)
	DayCycle.open_shop()
	var shop: ShopFront = await route(&"shop_front") as ShopFront
	assert_true(shop.open_shop())
	var session: CafeSession = shop.get_session()
	Engine.time_scale = 4.0
	var waited: int = -1
	for i: int in 3000:
		await get_tree().process_frame
		if waited < 0 and session.summary().guests_turned_away > 0:
			waited = 0
		if waited >= 0:
			waited += 1
			if waited > 300:
				break
	assert_gt(session.summary().guests_turned_away, 0, "a guest was turned away")
