extends RoutedTest
## Stage 2: the real combat scene, driven through its test API and with simulated input.

const K = preload("res://tests/support/combat_test_kit.gd")
const D = preload("res://tests/support/combat_scene_driver.gd")
const R = Targeting.Rule


func _ladder_deck() -> Array[CardData]:
	var out: Array[CardData] = []
	for i: int in 15:
		out.append(K.card(1 + i % 5, [K.dmg(1)], R.OPPONENT_FRONT, "Step%d" % (1 + i % 5)))
	return out


func _start(req: CombatRequest, instant: bool = true, settings: CombatSettings = null) -> CombatScene:
	var scene: CombatScene = await route(&"combat", D.payload(req, instant, false, settings)) as CombatScene
	assert_not_null(scene, "combat scene is current")
	await scene.wait_until_idle()
	return scene


func _assert_in_sync(scene: CombatScene, label: String = "") -> void:
	assert_eq(scene.get_view_state().diff_against(scene.get_engine()), "", "view mirrors engine %s" % label)


func test_no_payload_builds_the_default_fight() -> void:
	var scene: CombatScene = await route(&"combat") as CombatScene
	await scene.wait_until_idle()
	var engine: CombatEngine = scene.get_engine()
	var starter: Array[CardData] = (load(GameState.NEW_GAME_CONFIG_PATH) as NewGameConfig).get_starting_cards()
	assert_eq(engine.encounter, scene.default_encounter, "the default encounter")
	assert_eq(engine.enemies.size(), scene.default_encounter.enemies.size())
	assert_eq(engine.hand.size(), mini(engine.settings.hand_size, starter.size()), "a full opening hand")
	assert_eq(scene.get_hand_views().size(), engine.hand.size(), "one view per hand card")
	assert_eq(engine.draw_pile.size() + engine.hand.size(), starter.size(), "the starter deck")
	assert_not_null(scene.get_combatant_view(engine.enemies[0]))
	_assert_in_sync(scene)


func test_won_fight_through_the_scene() -> void:
	var req: CombatRequest = D.request(_ladder_deck(), [K.enemy(12), K.enemy(10)], 40, 11)
	var scene: CombatScene = await _start(req)
	var results: Array[CombatResult] = []
	scene.combat_finished.connect(func(r: CombatResult) -> void: results.append(r))
	var turns: int = D.play_until_over(scene)
	assert_true(scene.get_engine().is_over(), "fight over after %d turns" % turns)
	assert_eq(scene.get_engine().outcome, CombatEngine.Outcome.WON)
	_assert_in_sync(scene, "after the win")
	assert_true(scene.is_finished())
	assert_eq(scene.get_result().won, true)
	assert_eq(scene.get_result().health, 40, "enemies never acted")
	assert_false(scene.end_turn(), "no input after the fight")
	assert_false(scene.play_hand_card(0))
	scene.return_to_caller()
	scene.return_to_caller()
	assert_eq(results.size(), 1, "result reported exactly once")
	assert_true(results[0].won)


func test_lost_fight_through_the_scene() -> void:
	var hit: EnemyActionData = K.action([K.dmg(15)], R.OPPONENT_FRONT, "Smash")
	var foe: EnemyData = K.enemy(999, [hit], "Brute")
	var req: CombatRequest = D.request([K.card(5, [])], [foe], 40, 5)
	var scene: CombatScene = await _start(req)
	var guard: int = 0
	while not scene.get_engine().is_over() and guard < 10:
		guard += 1
		assert_true(scene.end_turn())
		_assert_in_sync(scene, "turn %d" % guard)
	assert_eq(scene.get_engine().outcome, CombatEngine.Outcome.LOST)
	assert_eq(scene.get_result().won, false)
	assert_eq(scene.get_result().health, 0)
	assert_eq(scene.get_result().turns, 3, "dies in the third enemy turn")


func test_long_sequences_with_many_replays_and_enemy_actions() -> void:
	var tick: EnemyActionData = K.action([K.dmg(1)], R.OPPONENT_FRONT, "Tick")
	var tock: EnemyActionData = K.action([K.blk(2, R.SELF)], R.OPPONENT_FRONT, "Tock")
	var foes: Array[EnemyData] = [K.enemy(999, [tick, tock]), K.enemy(999, [tock, tick]), K.enemy(999, [tick])]
	var req: CombatRequest = D.request(_ladder_deck(), foes, 9999, 21)
	var scene: CombatScene = await _start(req)
	for turn: int in 8:
		D.play_chain_turn(scene)
		assert_eq(scene.get_sequence_column().get_entry_count(), scene.get_engine().sequence.entries.size(), "column shows every entry")
		_assert_in_sync(scene, "turn %d" % turn)
	var longest: int = 0
	for ev: CombatEvent in scene.get_engine().event_log:
		if ev.type == CombatEvent.Type.ENTRY_ADDED:
			assert_false(ev.entry.is_enemy(), "enemy actions never join the sequence")
			longest = maxi(longest, ev.entry_index + 1)
	assert_gte(longest, 3, "a sequence of several cards was built within a turn")
	assert_gt(K.count_events(scene.get_engine(), CombatEvent.Type.ACTIVATION), 40, "many replays resolved")
	assert_false(scene.get_engine().is_over())


func test_many_seeds_stay_in_sync_with_a_random_player() -> void:
	for seed_value: int in 12:
		var req: CombatRequest = D.request(_ladder_deck(), [K.enemy(30, [K.action([K.dmg(4)])]), K.enemy(20)], 60, seed_value)
		var scene: CombatScene = await _start(req)
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var guard: int = 0
		while not scene.get_engine().is_over() and guard < 60:
			guard += 1
			var actions: Array[CombatAction] = scene.get_engine().legal_actions()
			var pick: CombatAction = actions[rng.randi_range(0, actions.size() - 1)]
			match pick.type:
				CombatAction.Type.PLAY:
					scene.play_hand_card(pick.hand_index)
				CombatAction.Type.SACRIFICE:
					scene.sacrifice_hand_card(pick.hand_index)
				_:
					scene.end_turn()
			_assert_in_sync(scene, "seed %d step %d" % [seed_value, guard])
		SceneRouter.goto(&"main_menu")
		await wait_for_scene(&"main_menu")


func test_drag_to_sacrifice_shows_mana_preview_and_sacrifices() -> void:
	var rules := CombatSettings.new()
	rules.mana_per_turn = 2
	rules.sacrifice_mana = 1
	var req: CombatRequest = D.request(_ladder_deck(), [K.enemy(99)], 40, 4)
	var scene: CombatScene = await _start(req, true, rules)
	var engine: CombatEngine = scene.get_engine()
	assert_eq(engine.mana, 2, "the pool starts the turn full")
	assert_true(scene.begin_drag(1))
	scene.drag_to(scene.get_zone_center(CombatScene.ZONE_SACRIFICE))
	assert_string_contains(scene.get_zone_hint(CombatScene.ZONE_SACRIFICE), "+1 mana")
	assert_eq(scene.get_zone_hint(CombatScene.ZONE_SEQUENCE), "", "only the hovered zone is highlighted")
	scene.drag_to(Vector2(900, 400))
	assert_eq(scene.get_zone_hint(CombatScene.ZONE_SACRIFICE), "", "highlight leaves with the pointer")
	scene.drag_to(scene.get_zone_center(CombatScene.ZONE_SACRIFICE))
	scene.drop_at(scene.get_zone_center(CombatScene.ZONE_SACRIFICE))
	await scene.wait_until_idle()
	assert_eq(engine.mana, 3, "every card gives the flat sacrifice mana")
	assert_eq(engine.hand.size(), 4)
	assert_eq(engine.discard_pile.size(), 1)
	assert_eq(scene.get_hand_views().size(), 4)
	assert_eq(scene.get_zone_hint(CombatScene.ZONE_SACRIFICE), "", "hint cleared after the drop")
	_assert_in_sync(scene)


func test_drag_over_sequence_previews_extend_break_and_unaffordable() -> void:
	var hand_costs: Array[int] = [1, 2, 4]
	var deck: Array[CardData] = []
	for c: int in hand_costs:
		deck.append(K.card(c, [K.dmg(1)]))
	var rules := CombatSettings.new()
	rules.mana_per_turn = 0
	rules.sacrifice_mana = 3
	var req: CombatRequest = D.request(deck, [K.enemy(99)], 40, 4)
	var scene: CombatScene = await _start(req, true, rules)
	var engine: CombatEngine = scene.get_engine()
	var by_cost: Dictionary[int, int] = {}
	for i: int in engine.hand.size():
		by_cost[engine.hand[i].cost] = i
	var seq_point: Vector2 = scene.get_zone_center(CombatScene.ZONE_SEQUENCE)
	# No mana yet: everything is unaffordable.
	scene.begin_drag(by_cost[1])
	scene.drag_to(seq_point)
	assert_string_contains(scene.get_zone_hint(CombatScene.ZONE_SEQUENCE), "UNAFFORDABLE")
	scene.drop_at(seq_point)
	assert_eq(engine.sequence.entries.size(), 0, "unaffordable drop plays nothing")
	assert_eq(engine.hand.size(), 3)
	# Sacrifice the cost-4 card (+3 mana, the flat sacrifice_mana of these rules), then the cost-2 card is playable.
	scene.sacrifice_hand_card(by_cost[4])
	by_cost.clear()
	for i: int in engine.hand.size():
		by_cost[engine.hand[i].cost] = i
	scene.begin_drag(by_cost[2])
	scene.drag_to(seq_point)
	var hint: String = scene.get_zone_hint(CombatScene.ZONE_SEQUENCE)
	assert_string_contains(hint, "STARTS", "empty sequence: any card starts it")
	assert_string_contains(hint, "Cost 2")
	scene.drop_at(seq_point)
	assert_eq(engine.sequence.entries.size(), 1, "dropping on the column plays the card")
	assert_eq(engine.mana, 1)
	by_cost.clear()
	for i: int in engine.hand.size():
		by_cost[engine.hand[i].cost] = i
	# Cost 1 after cost 2 in another colour: descending is off, so it breaks.
	scene.begin_drag(by_cost[1])
	scene.drag_to(seq_point)
	hint = scene.get_zone_hint(CombatScene.ZONE_SEQUENCE)
	assert_string_contains(hint, "BREAKS")
	scene.drop_at(Vector2(900, 400))
	assert_eq(engine.sequence.entries.size(), 1, "dropping outside the zones cancels")
	assert_eq(engine.hand.size(), 1)
	_assert_in_sync(scene)


func test_sequence_column_names_combinations_and_break_hint() -> void:
	var rules := CombatSettings.new()
	rules.allow_ascending = true
	rules.allow_same_cost = true
	rules.allow_same_kind = true
	rules.allow_descending = false
	var one_a: CardData = K.card(1, [K.dmg(1)], Targeting.Rule.OPPONENT_FRONT, "OneA", CardData.Kind.DEFENSE)
	var two: CardData = K.card(2, [K.dmg(1)], Targeting.Rule.OPPONENT_FRONT, "Two", CardData.Kind.UTILITY)
	var low: CardData = K.card(0, [K.dmg(1)], Targeting.Rule.OPPONENT_FRONT, "Low", CardData.Kind.ATTACK)
	var fuel_a: CardData = K.card(0, [K.dmg(1)])
	var fuel_b: CardData = K.card(0, [K.dmg(1)])
	var req: CombatRequest = D.request([one_a, two, low, fuel_a, fuel_b], [K.enemy(99)], 40, 4)
	var scene: CombatScene = await _start(req, true, rules)
	var engine: CombatEngine = scene.get_engine()
	var column: SequenceColumn = scene.get_sequence_column()
	assert_eq(column.get_combination_text(), "Any card starts a sequence")
	scene.sacrifice_hand_card(engine.hand.find(fuel_a))
	scene.play_hand_card(engine.hand.find(one_a))
	assert_eq(column.get_combination_text(), "Next: cost 1, 2 or Defense")
	scene.begin_drag(engine.hand.find(two))
	scene.drag_to(scene.get_zone_center(CombatScene.ZONE_SEQUENCE))
	assert_string_contains(scene.get_zone_hint(CombatScene.ZONE_SEQUENCE), "EXTENDS: Ascending")
	scene.drop_at(Vector2(900, 400))
	scene.play_hand_card(engine.hand.find(two))
	assert_eq(column.get_combination_text(), "Next: cost 2, 3 or Utility")
	var seq_point: Vector2 = scene.get_zone_center(CombatScene.ZONE_SEQUENCE)
	scene.begin_drag(engine.hand.find(low))
	scene.drag_to(seq_point)
	var hint: String = scene.get_zone_hint(CombatScene.ZONE_SEQUENCE)
	assert_string_contains(hint, "BREAKS")
	assert_string_contains(hint, "Cost 0 Attack")
	scene.drop_at(seq_point)
	await scene.wait_until_idle()
	assert_eq(engine.sequence.entries.size(), 1, "the break restarted the sequence")
	assert_eq(column.get_entry_count(), 1)
	assert_eq(column.get_combination_text(), "Next: cost 0, 1 or Attack")
	_assert_in_sync(scene)


func test_double_click_plays_a_card_with_input_events() -> void:
	var deck: Array[CardData] = [K.card(0, [K.dmg(3)]), K.card(0, [K.dmg(3)]), K.card(0, [K.dmg(3)]), K.card(0, [K.dmg(3)]), K.card(0, [K.dmg(3)])]
	var req: CombatRequest = D.request(deck, [K.enemy(99)], 40, 4)
	var scene: CombatScene = await _start(req)
	var engine: CombatEngine = scene.get_engine()
	await wait_process_frames(2)
	var hand_card: HandCard = scene.get_hand_views()[2]
	var card_view: CardView = hand_card.get_node("%CardView") as CardView
	var center: Vector2 = hand_card.get_global_rect().get_center()
	# A headless window does not route the pointer to controls, so the events are delivered to the card
	# view's own input handler (what the engine would call) and the release to the viewport.
	for double: bool in [false, true]:
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = true
		press.double_click = double
		press.position = card_view.get_local_mouse_position()
		press.global_position = center
		card_view._gui_input(press)
		if not double:
			assert_true(scene.get_drag_active(), "first press starts a drag")
		var release := InputEventMouseButton.new()
		release.button_index = MOUSE_BUTTON_LEFT
		release.pressed = false
		release.position = center
		release.global_position = center
		scene.get_viewport().push_input(release)
		assert_false(scene.get_drag_active(), "release ends the drag")
	await scene.wait_until_idle()
	assert_eq(engine.sequence.entries.size(), 1, "double click played one card")
	assert_eq(engine.enemies[0].health, 96, "3 damage dealt once")
	assert_eq(engine.hand.size(), 4)


func test_input_is_blocked_while_playback_runs() -> void:
	var hit: EnemyActionData = K.action([K.dmg(1)], R.OPPONENT_FRONT, "Poke")
	var req: CombatRequest = D.request(_ladder_deck(), [K.enemy(99, [hit]), K.enemy(99, [hit])], 40, 8)
	var scene: CombatScene = await _start(req, false)
	scene.beat_seconds = 0.02
	assert_false(scene.is_animating())
	assert_true(scene.end_turn())
	assert_true(scene.is_animating(), "enemy turn plays back over time")
	assert_false(scene.end_turn(), "end turn ignored while animating")
	assert_false(scene.play_hand_card(0), "play ignored while animating")
	assert_false(scene.sacrifice_hand_card(0), "sacrifice ignored while animating")
	assert_false(scene.begin_drag(0), "drag ignored while animating")
	var engine: CombatEngine = scene.get_engine()
	assert_ne(scene.get_view_state().diff_against(engine), "", "the view lags behind the finished logic")
	await scene.wait_until_idle()
	assert_false(scene.is_animating())
	_assert_in_sync(scene)
	assert_true(scene.end_turn(), "input works again")
	await scene.wait_until_idle()


func test_pile_viewers_list_cards_and_block_play_while_open() -> void:
	var req: CombatRequest = D.request(_ladder_deck(), [K.enemy(99)], 40, 2)
	var scene: CombatScene = await _start(req)
	var engine: CombatEngine = scene.get_engine()
	scene.open_pile(true)
	assert_true(scene.get_pile_viewer().visible)
	assert_eq(scene.get_pile_viewer().get_card_count(), engine.draw_pile.size())
	assert_false(scene.end_turn(), "cannot act with the viewer open")
	scene.get_pile_viewer().close()
	scene.sacrifice_hand_card(0)
	scene.open_pile(false)
	assert_eq(scene.get_pile_viewer().get_card_count(), 1, "discard pile holds the sacrificed card")
	scene.get_pile_viewer().close()
	assert_false(scene.get_pile_viewer().visible)
	assert_true(scene.end_turn())


func test_combat_returns_the_result_to_the_caller() -> void:
	var req: CombatRequest = D.request(_ladder_deck(), [K.enemy(1)], 33, 3)
	var payload: Dictionary = D.payload(req, true, true)
	payload[SceneRouter.KEY_RETURN_SCENE] = &"dungeon_map"
	var scene: CombatScene = await route(&"combat", payload) as CombatScene
	await scene.wait_until_idle()
	var guard: int = 0
	while not scene.is_finished() and guard < 10:
		guard += 1
		D.play_chain_turn(scene)
	var back: Node = await wait_for_scene(&"dungeon_map")
	assert_not_null(back)
	var result: CombatResult = SceneRouter.current_payload.get(SceneRouter.KEY_COMBAT_RESULT) as CombatResult
	assert_not_null(result)
	assert_true(result.won)
	assert_eq(result.health, 33)


func test_playback_animates_with_real_timing() -> void:
	var req: CombatRequest = D.request(_ladder_deck(), [K.enemy(14, [K.action([K.dmg(2)])]), K.enemy(10)], 40, 6)
	var scene: CombatScene = await _start(req, false)
	scene.beat_seconds = 0.01
	scene.playback_speed = 4.0
	var engine: CombatEngine = scene.get_engine()
	var steps: int = 0
	while not engine.is_over() and steps < 200:
		steps += 1
		var actions: Array[CombatAction] = engine.legal_actions()
		var picked: CombatAction = actions[actions.size() - 1]
		for action: CombatAction in actions:
			if action.type == CombatAction.Type.PLAY:
				picked = action
				break
		if picked.type == CombatAction.Type.END_TURN and engine.hand.size() > 1 and engine.mana < 3:
			picked = CombatAction.make(CombatAction.Type.SACRIFICE, 0)
		match picked.type:
			CombatAction.Type.PLAY:
				assert_true(scene.play_hand_card(picked.hand_index))
			CombatAction.Type.SACRIFICE:
				assert_true(scene.sacrifice_hand_card(picked.hand_index))
			_:
				assert_true(scene.end_turn())
		await scene.wait_until_idle()
		_assert_in_sync(scene, "step %d" % steps)
	assert_true(engine.is_over(), "fight ended within %d steps" % steps)
	await wait_process_frames(2)


func test_turn_that_ends_by_itself_shows_the_notice_and_stays_in_sync() -> void:
	# Hand: one free card and one cost-5 card that a sacrifice (1 mana) can never pay for.
	var deck: Array[CardData] = [K.card(0, [K.dmg(1)], R.OPPONENT_FRONT, "Free"), K.card(5, [K.dmg(1)], R.OPPONENT_FRONT, "Dear")]
	var req: CombatRequest = D.request(deck, [K.enemy(99, [K.action([K.dmg(2)], R.OPPONENT_FRONT, "Poke")])], 40, 4)
	var scene: CombatScene = await _start(req, false)
	scene.beat_seconds = 0.01
	var engine: CombatEngine = scene.get_engine()
	assert_eq(engine.turn, 1)
	assert_false(scene.is_turn_notice_visible())
	assert_true(scene.play_hand_card(engine.hand.find(deck[0])))
	var seen: bool = false
	while scene.is_animating():
		seen = seen or scene.is_turn_notice_visible()
		await get_tree().process_frame
	assert_true(seen, "the TURN OVER notice showed during playback")
	assert_false(scene.is_turn_notice_visible(), "and hid again")
	assert_eq(engine.turn, 2, "the turn ended by itself and the enemy acted")
	assert_eq(engine.witch.health, 38)
	assert_eq(scene.get_sequence_column().get_entry_count(), 0, "the sequence column cleared")
	_assert_in_sync(scene, "after the automatic end")
