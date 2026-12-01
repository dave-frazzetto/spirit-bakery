extends GutTest
## Turn flow, mana, hand rules, end conditions, legal actions (SDD 7.2, 11.1, 10.9).

const K = preload("res://tests/support/combat_test_kit.gd")
const R = Targeting.Rule


func _deck(n: int) -> Array[CardData]:
	var out: Array[CardData] = []
	for i: int in n:
		out.append(K.card(i % 3, [K.dmg(1)]))
	return out


func _request(deck: Array[CardData], foes: Array[EnemyData], rng_seed: int = 3) -> CombatRequest:
	var enc := EncounterData.new()
	enc.enemies = foes
	var req := CombatRequest.new()
	req.encounter = enc
	req.deck = deck
	req.rng_seed = rng_seed
	return req


func test_from_request_draws_a_full_hand_and_starts_turn_one() -> void:
	var rules := CombatSettings.new()
	rules.mana_per_turn = 4
	var e: CombatEngine = CombatEngine.from_request(_request(_deck(14), [K.enemy(50)]), rules)
	assert_eq(e.hand.size(), 5)
	assert_eq(e.draw_pile.size(), 9)
	assert_eq(e.turn, 1)
	assert_eq(e.mana, 4, "the first turn starts with a full mana pool")
	assert_eq(e.outcome, CombatEngine.Outcome.ONGOING)


func test_same_seed_same_hand_different_seed_differs() -> void:
	var deck: Array[CardData] = _deck(14)
	var a: CombatEngine = CombatEngine.from_request(_request(deck, [K.enemy(50)], 5), CombatSettings.new())
	var b: CombatEngine = CombatEngine.from_request(_request(deck, [K.enemy(50)], 5), CombatSettings.new())
	assert_eq(a.hand, b.hand)
	var differs: bool = false
	for s: int in range(6, 20):
		var c: CombatEngine = CombatEngine.from_request(_request(deck, [K.enemy(50)], s), CombatSettings.new())
		if c.hand != a.hand:
			differs = true
	assert_true(differs)


func test_deck_resources_are_not_mutated() -> void:
	var deck: Array[CardData] = _deck(6)
	var snapshot: Array[CardData] = deck.duplicate()
	var e: CombatEngine = CombatEngine.from_request(_request(deck, [K.enemy(50)]), CombatSettings.new())
	e.end_turn()
	assert_eq(deck, snapshot, "request deck untouched")


func test_hand_tops_up_to_five_without_discarding() -> void:
	var e: CombatEngine = K.engine([K.enemy(50)], _deck(2), _deck(10))
	e.end_turn()
	assert_eq(e.hand.size(), 5, "2 kept + 3 drawn")


func test_no_maximum_hand_size() -> void:
	var e: CombatEngine = K.engine([K.enemy(50)], _deck(8), _deck(10))
	e.end_turn()
	assert_eq(e.hand.size(), 8, "never discards, never draws when above 5")
	e.draw_cards(4)
	assert_eq(e.hand.size(), 12)


func _mana_rules(per_turn: int, per_sacrifice: int) -> CombatSettings:
	var rules := CombatSettings.new()
	rules.mana_per_turn = per_turn
	rules.sacrifice_mana = per_sacrifice
	return rules


func test_mana_lost_at_end_of_turn() -> void:
	var e: CombatEngine = K.engine([K.enemy(50)], [K.card(0, [])], _deck(10), [], _mana_rules(3, 1))
	e.mana = 2
	e.end_turn()
	var lost: Array[int] = []
	for ev: CombatEvent in e.event_log:
		if ev.type == CombatEvent.Type.MANA_LOST:
			lost.append(ev.amount)
	assert_eq(lost, [2] as Array[int], "the unspent 2 mana are discarded")
	assert_eq(e.mana, 3, "not carried over: the new turn starts with mana_per_turn")


func test_mana_pool_resets_every_turn() -> void:
	var e: CombatEngine = K.engine([K.enemy(50)], [], _deck(10), [], _mana_rules(4, 1))
	for t: int in 3:
		e.end_turn()
		assert_eq(e.mana, 4, "turn %d starts with the full pool" % e.turn)
		e.mana = 0
	e.end_turn()
	assert_eq(e.mana, 4, "an empty pool refills too")


func test_turn_start_records_mana_right_after_the_turn_starts() -> void:
	var e: CombatEngine = K.engine([K.enemy(50)], [], _deck(10), [], _mana_rules(3, 1))
	e.witch.block = 2
	e.take_events()
	e.end_turn()
	var types: Array[CombatEvent.Type] = []
	var mana_event: CombatEvent = null
	var seen_start: bool = false
	for ev: CombatEvent in e.take_events():
		if ev.type == CombatEvent.Type.PLAYER_TURN_STARTED:
			seen_start = true
		if seen_start and ev.type in [CombatEvent.Type.PLAYER_TURN_STARTED, CombatEvent.Type.MANA_CHANGED, CombatEvent.Type.BLOCK_CLEARED, CombatEvent.Type.CARDS_DRAWN]:
			types.append(ev.type)
			if ev.type == CombatEvent.Type.MANA_CHANGED:
				mana_event = ev
	assert_eq(types, [CombatEvent.Type.PLAYER_TURN_STARTED, CombatEvent.Type.MANA_CHANGED, CombatEvent.Type.BLOCK_CLEARED, CombatEvent.Type.CARDS_DRAWN])
	assert_eq(mana_event.amount, 3)


func test_sacrifice_gives_flat_mana_whatever_the_card() -> void:
	var cheap: CardData = K.card(0, [])
	var dear: CardData = K.card(5, [K.dmg(9)])
	var e: CombatEngine = K.engine([K.enemy(50)], [cheap, dear], [], [], _mana_rules(3, 2))
	assert_true(e.sacrifice_card(1))
	assert_eq(e.mana, 2)
	assert_true(e.sacrifice_card(0))
	assert_eq(e.mana, 4, "a cost-0 and a cost-5 card give the same")
	assert_eq(e.discard_pile, [dear, cheap] as Array[CardData], "sacrificed cards go to the discard pile")
	assert_eq(e.sequence.entries.size(), 0)
	var amounts: Array[int] = []
	for ev: CombatEvent in e.event_log:
		if ev.type == CombatEvent.Type.CARD_SACRIFICED:
			amounts.append(ev.amount)
	assert_eq(amounts, [2, 2] as Array[int])


func test_unplayed_cards_stay_in_hand() -> void:
	var keep: CardData = K.card(2, [])
	var e: CombatEngine = K.engine([K.enemy(50)], [keep], _deck(10))
	e.end_turn()
	assert_true(e.hand.has(keep))


func test_turn_counter_and_result() -> void:
	var e: CombatEngine = K.engine([K.enemy(5)], [K.card(0, [K.dmg(5)])])
	e.end_turn()
	e.end_turn()
	e.hand = [K.card(0, [K.dmg(5)])]
	e.play_card(0)
	var result: CombatResult = e.make_result()
	assert_true(result.won)
	assert_eq(result.turns, 3)
	assert_eq(result.health, 40)


func test_intent_follows_the_action_loop() -> void:
	var a1: EnemyActionData = K.action([K.dmg(1)], R.OPPONENT_FRONT, "One")
	var a2: EnemyActionData = K.action([K.dmg(2)], R.OPPONENT_FRONT, "Two")
	var e: CombatEngine = K.engine([K.enemy(50, [a1, a2])])
	assert_eq(e.get_intent(e.enemies[0]), a1)
	e.end_turn()
	assert_eq(e.get_intent(e.enemies[0]), a2)
	e.end_turn()
	assert_eq(e.get_intent(e.enemies[0]), a1, "loops")
	assert_eq(e.witch.health, 40 - 1 - 2)


func test_enemies_act_front_to_back() -> void:
	var a: EnemyActionData = K.action([K.dmg(1)], R.OPPONENT_FRONT, "FrontAct")
	var b: EnemyActionData = K.action([K.dmg(1)], R.OPPONENT_FRONT, "BackAct")
	var e: CombatEngine = K.engine([K.enemy(9, [a], "F"), K.enemy(9, [b], "B")])
	e.end_turn()
	var acted: Array[String] = []
	for ev: CombatEvent in e.event_log:
		if ev.type == CombatEvent.Type.ACTIVATION:
			acted.append(ev.action.display_name)
	assert_eq(acted, ["FrontAct", "BackAct"])


# End conditions ----------------------------------------------------------------------------------

func test_all_enemies_dead_mid_sequence_wins_immediately_and_skips_the_rest() -> void:
	var first: CardData = K.card(0, [K.dmg(10)])
	var second: CardData = K.card(1, [K.blk(5)])
	var e: CombatEngine = K.engine([K.enemy(10)], [first, second])
	e.mana = 1
	e.play_card(0)
	assert_true(e.is_over())
	assert_eq(e.outcome, CombatEngine.Outcome.WON)
	assert_eq(e.witch.block, 0)
	# Sequence [first, second] where first kills: second is skipped.
	var e2: CombatEngine = K.engine([K.enemy(10)], [K.card(0, [K.dmg(4)]), K.card(1, [K.blk(5)]), K.card(2, [K.dmg(10)])])
	e2.mana = 3
	e2.play_card(0)
	e2.play_card(0)
	assert_eq(e2.witch.block, 5)
	e2.play_card(0)
	assert_eq(e2.outcome, CombatEngine.Outcome.WON)
	assert_eq(e2.witch.block, 5, "block replay after the killing blow never happened")


func test_win_stops_the_replay_midway() -> void:
	# Sequence: [kill-the-only-enemy card, block card]; the replay stops once the enemy dies.
	var kill: CardData = K.card(0, [K.dmg(4)])
	var blocker: CardData = K.card(1, [K.blk(5)])
	var big: CardData = K.card(2, [K.dmg(3)])
	var e: CombatEngine = K.engine([K.enemy(11)], [kill, blocker, big])
	e.mana = 3
	e.play_card(0)
	e.play_card(0)
	assert_eq(e.witch.block, 5)
	assert_eq(e.enemies[0].health, 7 - 4)
	e.play_card(0)
	assert_eq(e.outcome, CombatEngine.Outcome.WON, "4 + 3 = enough on the third resolution of kill")
	assert_eq(e.witch.block, 5, "blocker did not resolve a second time")


func test_witch_dies_on_enemy_turn_ends_fight_and_later_enemies_do_not_act() -> void:
	var hit: EnemyActionData = K.action([K.dmg(50)])
	var e: CombatEngine = K.engine([K.enemy(10, [hit], "A"), K.enemy(10, [hit], "B")])
	e.end_turn()
	assert_eq(e.outcome, CombatEngine.Outcome.LOST)
	assert_eq(K.count_events(e, CombatEvent.Type.ACTIVATION), 1, "second enemy never acted")


func test_no_actions_after_fight_over() -> void:
	var e: CombatEngine = K.engine([K.enemy(1)], [K.card(0, [K.dmg(5)]), K.card(0, [K.dmg(5)])])
	e.play_card(0)
	assert_true(e.is_over())
	assert_false(e.can_play(0))
	assert_false(e.sacrifice_card(0))
	assert_eq(e.legal_actions().size(), 0)
	e.end_turn()
	assert_eq(e.turn, 1)


# Legal actions / soft lock ----------------------------------------------------------------------

func test_end_turn_is_always_legal_even_with_empty_hand() -> void:
	var e: CombatEngine = K.engine([K.enemy(50)])
	var actions: Array[CombatAction] = e.legal_actions()
	assert_eq(actions.size(), 1)
	assert_eq(actions[0].type, CombatAction.Type.END_TURN)


func test_legal_actions_respect_mana() -> void:
	var e: CombatEngine = K.engine([K.enemy(50)], [K.card(0, []), K.card(2, [])])
	var plays: int = 0
	var sacs: int = 0
	for a: CombatAction in e.legal_actions():
		if a.type == CombatAction.Type.PLAY:
			plays += 1
		elif a.type == CombatAction.Type.SACRIFICE:
			sacs += 1
	assert_eq(plays, 1, "only the free card is playable with 0 mana")
	assert_eq(sacs, 2)


func test_random_play_never_soft_locks() -> void:
	var rng := RandomNumberGenerator.new()
	for s: int in 30:
		rng.seed = s
		var foes: Array[EnemyData] = [K.enemy(30, [K.action([K.dmg(3)]), K.action([K.blk(4)], R.SELF)]), K.enemy(20, [K.action([K.dmg(5)])])]
		var req: CombatRequest = _request(_deck(14), foes, s)
		var e: CombatEngine = CombatEngine.from_request(req, CombatSettings.new())
		var guard: int = 0
		while not e.is_over() and guard < 400:
			guard += 1
			var actions: Array[CombatAction] = e.legal_actions()
			assert_gt(actions.size(), 0, "always at least END_TURN")
			var a: CombatAction = actions[rng.randi_range(0, actions.size() - 1)]
			match a.type:
				CombatAction.Type.PLAY:
					e.play_card(a.hand_index)
				CombatAction.Type.SACRIFICE:
					e.sacrifice_card(a.hand_index)
				_:
					e.end_turn()
		assert_true(e.is_over(), "fight %d finished" % s)


func test_clone_is_independent_and_equivalent() -> void:
	var req: CombatRequest = _request(_deck(14), [K.enemy(30, [K.action([K.dmg(3)])])], 9)
	var e: CombatEngine = CombatEngine.from_request(req, CombatSettings.new())
	var start_mana: int = e.mana
	var copy: CombatEngine = e.clone()
	e.sacrifice_card(0)
	assert_eq(copy.hand.size(), 5)
	assert_eq(copy.mana, start_mana)
	copy.end_turn()
	assert_eq(e.turn, 1)
	assert_eq(copy.turn, 2)
	var a: CombatEngine = CombatEngine.from_request(req, CombatSettings.new())
	var b: CombatEngine = a.clone()
	a.end_turn()
	b.end_turn()
	assert_eq(a.hand, b.hand, "same rng state gives same draws")


#region Auto end turn (second prototype SDD)
func _foe() -> EnemyData:
	return K.enemy(100, [K.action([K.dmg(1)])])


func test_playing_the_last_card_ends_the_turn_by_itself() -> void:
	var slam: EnemyActionData = K.action([K.dmg(3)])
	var e: CombatEngine = K.auto_end(K.engine([K.enemy(100, [slam])], [K.card(0, [K.dmg(1)])]))
	assert_true(e.play_card(0))
	assert_eq(K.count_events(e, CombatEvent.Type.TURN_AUTO_ENDED), 1)
	assert_eq(e.turn, 2, "enemies acted and the next turn started")
	assert_eq(e.witch.health, 37)
	assert_eq(e.phase, CombatEngine.Phase.PLAYER_TURN)


func test_turn_does_not_end_while_a_sacrifice_could_pay_for_a_card() -> void:
	var e: CombatEngine = K.auto_end(K.engine([_foe()], [K.card(2, [K.dmg(1)]), K.card(3, [K.dmg(1)])], [], [], _mana_rules(3, 1)))
	e.mana = 1
	assert_true(e.has_playable_card(), "1 mana + sacrificing the cost-3 card (1 mana) pays for the cost-2 card")
	assert_true(e.sacrifice_card(1))
	assert_eq(e.turn, 1, "still the player's turn")
	assert_eq(K.count_events(e, CombatEvent.Type.TURN_AUTO_ENDED), 0)
	assert_true(e.play_card(0))
	assert_eq(e.turn, 2, "nothing left: the turn ended by itself")


func test_turn_ends_when_no_card_can_be_paid_for_even_by_sacrificing() -> void:
	var e: CombatEngine = K.auto_end(K.engine([_foe()], [K.card(0, [K.dmg(1)]), K.card(5, [K.dmg(1)]), K.card(5, [K.dmg(1)])], [], [], _mana_rules(3, 1)))
	e.mana = 3
	assert_true(e.play_card(0))
	assert_eq(K.count_events(e, CombatEvent.Type.TURN_AUTO_ENDED), 1)
	assert_eq(e.turn, 2)


func test_leftover_mana_counts_towards_playable_cards() -> void:
	var e: CombatEngine = K.auto_end(K.engine([_foe()], [K.card(0, [K.dmg(1)]), K.card(3, [K.dmg(1)])]))
	e.mana = 3
	assert_true(e.play_card(0))
	assert_eq(e.turn, 1, "3 mana still pays for the cost-3 card")
	assert_true(e.play_card(0))
	assert_eq(e.turn, 2)


func test_auto_end_clears_the_sequence_like_end_turn() -> void:
	var e: CombatEngine = K.auto_end(K.engine([_foe()], [K.card(0, [K.dmg(1)])]))
	e.play_card(0)
	assert_eq(e.sequence.entries.size(), 0)
	var types: Array[CombatEvent.Type] = []
	for ev: CombatEvent in e.event_log:
		if ev.type in [CombatEvent.Type.TURN_AUTO_ENDED, CombatEvent.Type.SEQUENCE_CLEARED, CombatEvent.Type.ENEMY_TURN_STARTED]:
			types.append(ev.type)
	assert_eq(types, [CombatEvent.Type.TURN_AUTO_ENDED, CombatEvent.Type.SEQUENCE_CLEARED, CombatEvent.Type.ENEMY_TURN_STARTED])


func test_auto_end_switched_off_leaves_the_turn_to_the_player() -> void:
	var e: CombatEngine = K.engine([_foe()], [K.card(0, [K.dmg(1)])])
	e.play_card(0)
	assert_eq(e.turn, 1)
	assert_eq(K.count_events(e, CombatEvent.Type.TURN_AUTO_ENDED), 0)




func test_a_hand_that_can_never_play_does_not_loop_the_fight() -> void:
	# Empty deck: every turn starts with an empty hand. Only one turn in a row ends on its own at its start.
	var e: CombatEngine = K.auto_end(K.engine([K.enemy(100, [K.action([K.blk(1)])])], []))
	e.end_turn()
	assert_eq(e.turn, 3, "turn 2 started with nothing and ended by itself; turn 3 waits")
	assert_eq(e.phase, CombatEngine.Phase.PLAYER_TURN)
	assert_eq(K.count_events(e, CombatEvent.Type.TURN_AUTO_ENDED), 1, "one skip per player action")
	e.end_turn()
	assert_eq(e.turn, 5, "pressing End Turn is a player action: turn 4 skips itself again, turn 5 waits")
	assert_eq(K.count_events(e, CombatEvent.Type.TURN_AUTO_ENDED), 2)


func test_a_turn_that_starts_with_nothing_playable_ends_by_itself() -> void:
	var e: CombatEngine = K.auto_end(K.engine([_foe()], [K.card(0, [K.dmg(1)]), K.card(5, [K.dmg(1)])], [], [], _mana_rules(3, 1)))
	e.settings.hand_size = 1
	e.play_card(0)
	assert_eq(e.turn, 3, "turn 1 ended after the play, turn 2 started with only the cost-5 card and ended too")
	assert_eq(K.count_events(e, CombatEvent.Type.TURN_AUTO_ENDED), 2)
	assert_eq(e.phase, CombatEngine.Phase.PLAYER_TURN, "turn 3 waits for the player")


func test_turn_start_mana_counts_towards_playable_cards() -> void:
	# Turn 2 starts with the full pool: a cost-3 card is playable without any sacrifice, so the turn waits.
	var e: CombatEngine = K.auto_end(K.engine([_foe()], [K.card(0, [K.dmg(1)]), K.card(3, [K.dmg(1)])], [], [], _mana_rules(3, 1)))
	e.settings.hand_size = 1
	e.mana = 3
	e.play_card(0)
	assert_eq(e.turn, 1, "3 mana still pay for the cost-3 card")
	e.mana = 0
	e.end_turn()
	assert_eq(e.turn, 2)
	assert_eq(e.mana, 3)
	assert_eq(K.count_events(e, CombatEvent.Type.TURN_AUTO_ENDED), 0, "the refilled pool pays for the cost-3 card")


func test_sacrificing_any_card_is_allowed_on_the_player_turn() -> void:
	var e: CombatEngine = K.engine([_foe()], [K.card(0, [K.dmg(1)]), K.card(4, [K.dmg(1)])], [], [], _mana_rules(3, 1))
	assert_true(e.can_sacrifice(0), "even a card the player could afford")
	assert_true(e.can_sacrifice(1))
	assert_false(e.can_sacrifice(2), "out of range")


func test_bots_never_end_a_turn_that_already_ended_by_itself() -> void:
	for policy: CombatBot.Policy in [CombatBot.Policy.GREEDY, CombatBot.Policy.RANDOM, CombatBot.Policy.STRONG]:
		var e: CombatEngine = K.auto_end(K.engine([K.enemy(100, [K.action([K.dmg(1)])])], [K.card(0, [K.dmg(1)])], [K.card(0, [K.dmg(1)])]))
		CombatBot.new(policy, 5).play_turn(e)
		assert_eq(e.witch.health, 39, "%s: the enemy acted exactly once" % CombatBot.Policy.keys()[policy])
#endregion
