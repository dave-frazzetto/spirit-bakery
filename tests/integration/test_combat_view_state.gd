extends GutTest
## CombatViewState (what the scene shows) must equal the engine state once every event has been applied,
## for any fight. This is what keeps the animated playback honest.

const K = preload("res://tests/support/combat_test_kit.gd")
const R = Targeting.Rule


func _deck() -> Array[CardData]:
	var out: Array[CardData] = []
	for i: int in 16:
		var effects: Array[CardEffect] = [K.dmg(2 + i % 3)]
		if i % 4 == 0:
			effects.append(K.sugar(1))
		if i % 5 == 0:
			effects.append(K.blk(3))
		if i % 6 == 0:
			effects.append(K.draw(1))
		if i % 7 == 0:
			effects.append(K.heal(2))
		out.append(K.card(i % 5, effects, 1 + i % 3))
	return out


func _foes() -> Array[EnemyData]:
	var smack: EnemyActionData = K.action([K.dmg(3)], R.OPPONENT_FRONT, "Smack")
	var wall: EnemyActionData = K.action([K.blk(5, R.SELF)], R.OPPONENT_FRONT, "Wall")
	var rally: EnemyActionData = K.action([K.status_fx(2, 2, R.ALLY_ALL)], R.OPPONENT_FRONT, "Rally")
	return [K.enemy(18, [wall, smack], "A"), K.enemy(14, [smack, rally], "B"), K.enemy(10, [rally, smack, smack], "C")]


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
				_drain(engine, state)
				assert_eq(state.diff_against(engine), "", "policy %d seed %d turn %d" % [policy, rng_seed, turns])
			assert_eq(state.finished, engine.is_over())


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
