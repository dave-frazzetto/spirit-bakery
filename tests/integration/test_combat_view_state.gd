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
			effects.append(K.mana(1))
		if i % 5 == 0:
			effects.append(K.blk(3))
		if i % 6 == 0:
			effects.append(K.draw(1))
		if i % 7 == 0:
			effects.append(K.heal(2))
		if i % 4 == 1:
			effects.append(K.sleep_fx(R.OPPONENT_BACK))
		if i % 4 == 2:
			effects.append(K.tempt_fx())
		if i % 8 == 3:
			effects.append(K.echo(1))
		if i % 8 == 5:
			effects.append(K.frail_fx(1))
		if i % 3 == 2:
			# A spender (lit or unlit by the meter it meets): the shown gates must follow the engine's.
			effects.push_front(K.spend(1 + i % 4))
			effects.append(K.paid(K.dmg(2)))
		var card: CardData = K.card(i % 5, effects, R.OPPONENT_FRONT, "", 1 + i % 3)
		card.wildcard = i % 5 == 4
		out.append(card)
	return out


## Every dream trait in play: reactive block, shield charges (spent and gained), Restless (immune to Sleep), Spores, the
## Swell attack bonus, a phase two that cleanses.
func _foes() -> Array[EnemyData]:
	var smack: EnemyActionData = K.action([K.dmg(3)], R.OPPONENT_FRONT, "Smack")
	var wall: EnemyActionData = K.action([K.blk(5, R.SELF), K.shield_fx(1)], R.OPPONENT_FRONT, "Wall")
	var rally: EnemyActionData = K.action([K.status_fx(2, 1, R.ALLY_ALL)], R.OPPONENT_FRONT, "Rally")
	var spore: CardData = K.card(0, [K.dmg(1, R.SELF)], R.SELF, "Spore")
	var infest: EnemyActionData = K.action([K.add_cards(spore, 2, true), K.add_cards(spore, 1, false)], R.OPPONENT_FRONT, "Infest")
	var gnaw: EnemyActionData = K.action([K.dmg(2), K.attack_bonus_fx(1)], R.OPPONENT_FRONT, "Gnaw")
	var alarm: EnemyActionData = K.action([WakeEffect.new()], R.ALLY_ALL, "Alarm")
	var a: EnemyData = K.enemy(18, [wall, smack, infest], "A")
	a.block_per_card_resolved = 1
	a.shield_charges = 2
	var b: EnemyData = K.enemy(14, [smack, rally, alarm], "B")
	b.immune_to = [&"sleep"]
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
			CombatEvent.Type.PHASE_CHANGED, CombatEvent.Type.EFFECT_FAILED, CombatEvent.Type.STATUS_EXPIRED,
			CombatEvent.Type.ATTACK_BONUS_CHANGED, CombatEvent.Type.SHIELD_CHANGED, CombatEvent.Type.GATE_RESOLVED]:
		assert_gt(seen.get(type, 0), 0, "the fixtures exercise %s" % CombatEvent.Type.keys()[type])


func test_events_apply_one_at_a_time_and_lag_the_engine() -> void:
	var pair: Array = _engine_and_state(3)
	var engine: CombatEngine = pair[0]
	var state: CombatViewState = pair[1]
	_drain(engine, state)
	var enemy: Combatant = engine.enemies[0]
	# Drop the front enemy's shield charges so the play's hits reach its health.
	enemy.shield_charges = 0
	state.shown[enemy].shield_charges = 0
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
	var card: CardData = engine.hand[1]
	engine.sacrifice_card(1)
	_drain(engine, state)
	assert_eq(state.hand, engine.hand)
	assert_eq(state.discard_count, 1)
	assert_false(state.hand.has(card) and engine.hand.count(card) != state.hand.count(card))


## Moonlight (gained, spent through a gate, expired at the end of the turn) and the end-of-turn hand discard (spores
## falling off) stay in sync with the engine.
func test_moonlight_and_hand_discard_stay_in_sync() -> void:
	var enc := EncounterData.new()
	var boss: EnemyData = K.enemy(80, [K.action([K.dmg(2)])], "Boss")
	boss.phase_two_at = 0.5
	boss.phase_two_actions = [K.action([K.dmg(3)])] as Array[EnemyActionData]
	enc.enemies = [boss, K.enemy(30, [K.action([K.blk(2, R.SELF)])], "Wall")] as Array[EnemyData]
	var deck: Array[CardData] = []
	var spore: CardData = K.card(0, [K.dmg(1, R.SELF)], R.SELF, "Spore")
	for i: int in 3:
		deck.append(K.card(0, [K.dmg(1)], R.OPPONENT_FRONT, "Beam"))
		deck.append(K.card(1, [K.echo(1)], R.SELF, "Channel"))
		deck.append(K.card(2, [K.spend(3), K.paid(K.halve())], R.OPPONENT_FRONT, "Eclipse"))
		deck.append(K.card(3, [K.spend(2), K.paid(K.mult_dmg(1, CardEffect.Counter.SEQUENCE_CARD))], R.OPPONENT_ALL, "Moonfall").with_spore(spore))
	var settings := CombatSettings.new()
	settings.allow_same_cost = false
	settings.allow_same_kind = false
	var engine := CombatEngine.new()
	engine.setup(enc, deck, 40, 40, 5, settings)
	var state: CombatViewState = CombatViewState.from_engine(engine)
	engine.start()
	_drain(engine, state)
	var bot := CombatBot.new(CombatBot.Policy.GREEDY, 3)
	var turns: int = 0
	while not engine.is_over() and turns < 12:
		turns += 1
		bot.play_turn(engine)
		_drain(engine, state)
		assert_eq(state.diff_against(engine), "", "turn %d" % turns)
	assert_gt(K.count_events(engine, CombatEvent.Type.HAND_DISCARDED) + (1 if engine.is_over() else 0), 0, "a hand was discarded or the fight ended")
	var gained: bool = engine.event_log.any(func(ev: CombatEvent) -> bool: return ev.type == CombatEvent.Type.STATUS_APPLIED and ev.status is MoonlightStatus)
	assert_true(gained, "Moonlight was gained")
	# A scripted turn too: the meter fills, a spender pays, then the end of the turn discards the hand and expires Moonlight.
	if not engine.is_over():
		engine.hand = [K.card(0, [K.blk(1)], R.SELF, "Gain"), K.card(1, [K.spend(1), K.paid(K.halve())], R.OPPONENT_FRONT, "Spend"), K.card(5, [])] as Array[CardData]
		state.hand = engine.hand.duplicate()
		engine.mana = 3
		_drain(engine, state)
		engine.play_card(0)
		engine.play_card(0)
		_drain(engine, state)
		assert_eq(state.diff_against(engine), "", "after gaining and spending")
		assert_eq(state.moonlight(), engine.moonlight(), "the shown Moonlight is the pool")
		engine.end_turn()
		_drain(engine, state)
		assert_eq(state.diff_against(engine), "", "after the hand discard and the expiry")
		assert_eq(state.moonlight(), 0, "the pool is empty after the expiry")


## Splits (SDD 6 FR-32): a spawned enemy is shown from fresh values when its ENEMY_SPAWNED is applied, even though the
## engine has already hit it further by then.
func test_splits_stay_in_sync() -> void:
	var spawn: EnemyData = K.enemy(6, [K.action([K.dmg(1)], R.OPPONENT_FRONT, "Nip")], "Spawn")
	spawn.shield_charges = 1
	var splitter: EnemyData = K.enemy(5, [K.action([K.dmg(2)])], "Splitter")
	splitter.on_death_effects = [K.spawn_fx(spawn, 2), K.dmg(1, R.OPPONENT_FRONT)] as Array[CardEffect]
	var enc := EncounterData.new()
	enc.enemies = [K.enemy(20, [K.action([K.dmg(1)])], "Front"), splitter] as Array[EnemyData]
	var engine := CombatEngine.new()
	engine.setup(enc, [] as Array[CardData], 40, 40, 3, CombatSettings.new())
	var state: CombatViewState = CombatViewState.from_engine(engine)
	engine.start()
	_drain(engine, state)
	# One play: kill the splitter, then the replay hits its first spawn (spending its shield) in the same burst.
	engine.hand = [K.card(0, [K.dmg(9)], R.OPPONENT_FRONT, "A"), K.card(1, [K.dmg(2)], R.OPPONENT_ALL, "B")] as Array[CardData]
	state.hand = engine.hand.duplicate()
	engine.mana = 3
	engine.play_card(0, engine.enemies[1])
	engine.play_card(0)
	_drain(engine, state)
	assert_gt(K.count_events(engine, CombatEvent.Type.ENEMY_SPAWNED), 0)
	assert_eq(state.diff_against(engine), "", "after the split")
	engine.end_turn()
	_drain(engine, state)
	assert_eq(state.diff_against(engine), "", "after the enemy turn")
