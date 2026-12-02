extends GutTest
## CombatViewState (what the scene shows) must equal the engine state once every event has been applied,
## for any fight. This is what keeps the animated playback honest.

const K = preload("res://tests/support/combat_test_kit.gd")
const R = Targeting.Rule


func _deck() -> Array[CardData]:
	var out: Array[CardData] = []
	for i: int in 16:
		var effects: Array[CardEffect] = [K.wake_dmg(2 + i % 3, i % 2)]
		if i % 4 == 0:
			effects.append(K.timed(K.mana(1), CardEffect.Timing.ONCE))
		if i % 5 == 0:
			effects.append(K.blk(3))
		if i % 6 == 0:
			effects.append(K.timed(K.draw(1), CardEffect.Timing.ONCE))
		if i % 7 == 0:
			effects.append(K.heal(2))
		if i % 4 == 1:
			effects.append(K.sleep_fx(R.OPPONENT_BACK))
		if i % 4 == 2:
			effects.append(K.charm_fx())
		if i % 8 == 3:
			effects.append(K.echo(1))
		var card: CardData = K.card(i % 5, effects, R.OPPONENT_FRONT, "", 1 + i % 3)
		card.wildcard = i % 5 == 4
		out.append(card)
	return out


## Every dream trait in play: reactive block, Restless on waking, Spores, a stacking Swell, a phase two that cleanses.
func _foes() -> Array[EnemyData]:
	var smack: EnemyActionData = K.action([K.dmg(3)], R.OPPONENT_FRONT, "Smack")
	var wall: EnemyActionData = K.action([K.blk(5, R.SELF)], R.OPPONENT_FRONT, "Wall")
	var rally: EnemyActionData = K.action([K.status_fx(2, 1, R.ALLY_ALL)], R.OPPONENT_FRONT, "Rally")
	var spore: CardData = K.card(0, [K.dmg(1, R.SELF)], R.SELF, "Spore")
	var infest: EnemyActionData = K.action([K.add_cards(spore, 2, true), K.add_cards(spore, 1, false)], R.OPPONENT_FRONT, "Infest")
	var gnaw: EnemyActionData = K.action([K.dmg(2), K.apply(K.swell_status(1), R.SELF)], R.OPPONENT_FRONT, "Gnaw")
	var alarm: EnemyActionData = K.action([WakeEffect.new()], R.ALLY_ALL, "Alarm")
	var a: EnemyData = K.enemy(18, [wall, smack, infest], "A")
	a.block_per_card_resolved = 1
	var b: EnemyData = K.enemy(14, [smack, rally, alarm], "B")
	b.wake_status = K.immunity([&"sleep"])
	var c: EnemyData = K.enemy(16, [rally, gnaw, smack], "C")
	c.phase_two_at = 0.5
	c.phase_two_actions = [gnaw, infest]
	c.phase_two_immune_to = [&"sleep"]
	return [a, b, c]


func _engine_and_state(rng_seed: int) -> Array:
	var enc := EncounterData.new()
	enc.enemies = _foes()
	var engine := CombatEngine.new()
	engine.setup(enc, _deck(), 40, 40, rng_seed, CombatSettings.new())
	var state: CombatViewState = CombatViewState.from_engine(engine)
	engine.start()
	return [engine, state]


func _drain(engine: CombatEngine, state: CombatViewState) -> void:
	for event: CombatEvent in engine.take_events():
		state.apply(event)


func test_greedy_and_random_fights_stay_in_sync_turn_by_turn() -> void:
	var seen: Dictionary[CombatEvent.Type, int] = {}
	for policy: CombatBot.Policy in [CombatBot.Policy.GREEDY, CombatBot.Policy.RANDOM]:
		for rng_seed: int in 8:
			var pair: Array = _engine_and_state(rng_seed)
			var engine: CombatEngine = pair[0]
			var state: CombatViewState = pair[1]
			var bot := CombatBot.new(policy, rng_seed + 1)
			_drain(engine, state)
			assert_eq(state.diff_against(engine), "", "start, policy %d seed %d" % [policy, rng_seed])
			var turns: int = 0
			while not engine.is_over() and turns < 30:
				bot.play_turn(engine)
				turns += 1
				for event: CombatEvent in engine.event_log.slice(engine._read_cursor):
					seen[event.type] = seen.get(event.type, 0) + 1
				_drain(engine, state)
				assert_eq(state.diff_against(engine), "", "policy %d seed %d turn %d" % [policy, rng_seed, turns])
			assert_eq(state.finished, engine.is_over())
	for type: CombatEvent.Type in [CombatEvent.Type.WOKEN, CombatEvent.Type.TURN_SKIPPED, CombatEvent.Type.CARDS_ADDED,
			CombatEvent.Type.PHASE_CHANGED, CombatEvent.Type.EFFECT_FAILED, CombatEvent.Type.STATUS_EXPIRED]:
		assert_gt(seen.get(type, 0), 0, "the fixtures exercise %s" % CombatEvent.Type.keys()[type])


func test_events_apply_one_at_a_time_and_lag_the_engine() -> void:
	var pair: Array = _engine_and_state(3)
	var engine: CombatEngine = pair[0]
	var state: CombatViewState = pair[1]
	_drain(engine, state)
	var enemy: Combatant = engine.enemies[0]
	engine.sacrifice_card(0)
	engine.sacrifice_card(0)
	engine.sacrifice_card(0)
	engine.take_events().map(func(e: CombatEvent) -> void: state.apply(e))
	var before_hp: int = state.shown[enemy].health
	for i: int in engine.hand.size():
		if engine.can_play(i):
			engine.play_card(i)
			break
	var events: Array[CombatEvent] = engine.take_events()
	var damage_events: int = 0
	for event: CombatEvent in events:
		if event.type == CombatEvent.Type.DAMAGE:
			damage_events += 1
			break
		state.apply(event)
	assert_eq(state.shown[enemy].health, before_hp, "health unchanged until its DAMAGE event is reached")
	if damage_events > 0:
		assert_ne(enemy.health, before_hp, "while the engine already holds the final value")


func test_hand_mirror_uses_the_hand_index_of_each_event() -> void:
	var pair: Array = _engine_and_state(9)
	var engine: CombatEngine = pair[0]
	var state: CombatViewState = pair[1]
	_drain(engine, state)
	var card: CardData = engine.hand[3]
	engine.sacrifice_card(3)
	_drain(engine, state)
	assert_eq(state.hand, engine.hand)
	assert_eq(state.discard_count, 1)
	assert_false(state.hand.has(card) and engine.hand.count(card) != state.hand.count(card))
