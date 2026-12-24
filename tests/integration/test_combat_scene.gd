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
	# A big hand of its own, so the chain is long enough to replay a lot (the hand rule itself is a unit test).
	var settings := CombatSettings.new()
	settings.hand_size = 5
	var scene: CombatScene = await _start(req, true, settings)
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


## Moonlight has its own meter beside the sequence column, not a badge under the witch (PRD new-moonlight-meter FR-20):
## STATUS_* events on her move it (0 when empty); a spender's entry shows its gate lit or unlit from GATE_RESOLVED (FR-21);
## holding a card over the column shows the preview's meter and the held spender's gate, cleared when the hold ends
## (FR-23); the end-of-turn hand discard removes the hand card views before the fresh hand.
func test_moonlight_meter_gates_and_hand_discard() -> void:
	var deck: Array[CardData] = []
	for i: int in 6:
		deck.append(K.card(0, [K.blk(1)], R.SELF, "Glow"))
	var req: CombatRequest = D.request(deck, [K.enemy(99)], 40, 4)
	var settings := CombatSettings.new()
	settings.auto_end_turn = false
	settings.hand_size = 4
	var scene: CombatScene = await _start(req, true, settings)
	var engine: CombatEngine = scene.get_engine()
	var witch_view: CombatantView = scene.get_combatant_view(engine.witch)
	var meter: MoonlightMeter = scene.get_moonlight_meter()
	assert_eq(meter.get_shown_value(), 0, "an empty meter reads 0")
	assert_true(scene.play_hand_card(0))
	await scene.wait_until_idle()
	assert_eq(meter.get_shown_value(), engine.moonlight(), "the meter shows the engine's value once the playback is done")
	assert_gt(meter.get_shown_value(), 0)
	assert_false(witch_view.get_status_text().contains("Moonlight"), "no status badge for Moonlight")
	# Two spenders: one the meter covers, one it never can.
	var have: int = engine.moonlight()
	var lit: CardData = K.card(0, [K.spend(have), K.paid(K.blk(1))], R.SELF, "Lit")
	var unlit: CardData = K.card(0, [K.spend(99), K.paid(K.blk(1))], R.SELF, "Unlit")
	engine.hand[0] = lit
	engine.hand[1] = unlit
	scene.get_view_state().hand[0] = lit
	scene.get_view_state().hand[1] = unlit
	scene.get_hand_views()[0].bind(0, lit)
	scene.get_hand_views()[1].bind(1, unlit)
	var preview: PlayOutcomePreview = engine.preview_play_outcome(0)
	assert_true(scene.begin_drag(0))
	scene.drag_to(scene.get_zone_center(CombatScene.ZONE_SEQUENCE))
	assert_eq(meter.get_prediction(), preview.moonlight_after, "the held card shows the meter after its play")
	assert_eq(scene.get_hand_views()[0].get_spend_preview(), SequenceEntry.GATE_LIT, "and that its gate would light")
	assert_eq(preview.moonlight_locked_by_play, have, "it would lock its cost")
	assert_true(meter.get_prediction_text().begins_with("→"), "and the meter shows what would be left")
	# Back over the hand (no zone there): the hold leaves the column.
	scene.drag_to(scene.get_hand_views().back().get_card_rect().get_center())
	assert_eq(meter.get_prediction(), -1, "leaving the column clears the prediction")
	assert_eq(scene.get_hand_views()[0].get_spend_preview(), SequenceEntry.GATE_NONE)
	scene.drag_to(scene.get_zone_center(CombatScene.ZONE_SEQUENCE))
	scene.drop_at(scene.get_zone_center(CombatScene.ZONE_SEQUENCE))
	await scene.wait_until_idle()
	assert_eq(meter.get_prediction(), -1, "no prediction after the drop")
	assert_eq(meter.get_shown_value(), preview.moonlight_after, "the preview agreed with the real play")
	assert_eq(meter.get_shown_locked(), engine.moonlight_locked, "the meter shows the locked Moonlight")
	assert_eq(meter.get_shown_locked(), have, "the spender's cost")
	assert_true(scene.play_hand_card(0))
	await scene.wait_until_idle()
	var column: SequenceColumn = scene.get_sequence_column()
	var entries: Array[SequenceEntry] = engine.sequence.entries
	assert_eq(column.get_gate(entries[entries.size() - 2]), SequenceEntry.GATE_LIT, "the paid spender is lit")
	assert_eq(column.get_gate(entries[entries.size() - 1]), SequenceEntry.GATE_UNLIT, "the short one is unlit")
	assert_eq(column.get_gate(entries[0]), SequenceEntry.GATE_NONE, "a plain card shows no moon")
	assert_true(scene.end_turn())
	await scene.wait_until_idle()
	assert_eq(meter.get_shown_value(), 0, "expired at the end of the turn")
	assert_eq(meter.get_shown_locked(), 0, "nothing stays locked")
	assert_gt(K.count_events(engine, CombatEvent.Type.HAND_DISCARDED), 0)
	assert_eq(scene.get_hand_views().size(), engine.hand.size(), "one view per card of the fresh hand")
	_assert_in_sync(scene)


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
					scene.play_hand_card(pick.hand_index, scene.get_engine().enemies.find(pick.target))
				CombatAction.Type.SACRIFICE:
					scene.sacrifice_hand_card(pick.hand_index)
				_:
					scene.end_turn()
			_assert_in_sync(scene, "seed %d step %d" % [seed_value, guard])
		SceneRouter.goto(&"main_menu")
		await wait_for_scene(&"main_menu")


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


func test_combat_returns_the_result_to_the_caller() -> void:
	var req: CombatRequest = D.request(_ladder_deck(), [K.enemy(1)], 33, 3)
	var payload: Dictionary = D.payload(req, true, true)
	payload[SceneRouter.KEY_RETURN_SCENE] = &"main_menu"
	var scene: CombatScene = await route(&"combat", payload) as CombatScene
	await scene.wait_until_idle()
	var guard: int = 0
	while not scene.is_finished() and guard < 10:
		guard += 1
		D.play_chain_turn(scene)
	var back: Node = await wait_for_scene(&"main_menu")
	assert_not_null(back)
	var result: CombatResult = SceneRouter.current_payload.get(SceneRouter.KEY_COMBAT_RESULT) as CombatResult
	assert_not_null(result)
	assert_true(result.won)
	assert_eq(result.health, 33)
