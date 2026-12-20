extends GutTest
## Turn flow, mana, hand, enemies, fight end, legal actions (PRD second-prototype-turn-flow, static-mana-pool): one broad
## test per rule, so a redesign of a rule means editing one test, plus a few safety nets that hold for any design.
## Numbers come from the fixtures (combat_test_kit.gd) and each test's own CombatSettings.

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


func _rules(per_turn: int, per_sacrifice: int, hand_size: int = 5) -> CombatSettings:
	var rules := CombatSettings.new()
	rules.mana_per_turn = per_turn
	rules.sacrifice_mana = per_sacrifice
	rules.hand_size = hand_size
	return rules


func _foe() -> EnemyData:
	return K.enemy(100, [K.action([K.dmg(1)])])


## Amounts of every event of [param type] in [param events].
func _amounts(events: Array[CombatEvent], type: CombatEvent.Type) -> Array[int]:
	var out: Array[int] = []
	for ev: CombatEvent in events:
		if ev.type == type:
			out.append(ev.amount)
	return out


## Types of the events in [param events] that are one of [param wanted], in order.
func _types(events: Array[CombatEvent], wanted: Array[CombatEvent.Type]) -> Array[CombatEvent.Type]:
	var out: Array[CombatEvent.Type] = []
	for ev: CombatEvent in events:
		if ev.type in wanted:
			out.append(ev.type)
	return out


## Rule (SDD 6 FR-6): a fight starts on turn 1 with hand_size cards; at the end of the turn the whole hand is discarded
## (HAND_DISCARDED, after SEQUENCE_CLEARED and before the witch's statuses expire; spores fall off) and a fresh
## hand_size is drawn; effect draws are bounded only by the piles.
func test_hand_draw() -> void:
	var rules: CombatSettings = _rules(4, 1, 4)
	var e: CombatEngine = CombatEngine.from_request(_request(_deck(14), [K.enemy(50)]), rules)
	assert_eq(e.hand.size(), rules.hand_size)
	assert_eq(e.draw_pile.size(), 14 - rules.hand_size)
	assert_eq(e.turn, 1)
	assert_eq(e.outcome, CombatEngine.Outcome.ONGOING)
	var plain: CardData = K.card(2, [])
	var spore: CardData = K.card(0, [K.dmg(1, R.SELF)], R.SELF, "Spore")
	var spored: CardData = K.card(1, []).with_spore(spore)
	e = K.engine([K.enemy(50)], [plain, spored], _deck(10), [], rules)
	e.witch.add_status(K.frail_status())
	e.take_events()
	e.end_turn()
	var events: Array[CombatEvent] = e.take_events()
	var T := CombatEvent.Type
	assert_eq(_amounts(events, T.HAND_DISCARDED), [2] as Array[int], "the whole hand is discarded")
	assert_eq(_types(events, [T.HAND_DISCARDED, T.STATUS_EXPIRED, T.ENEMY_TURN_STARTED]),
		[T.HAND_DISCARDED, T.STATUS_EXPIRED, T.ENEMY_TURN_STARTED] as Array[CombatEvent.Type])
	assert_eq(e.hand.size(), rules.hand_size, "a fresh hand")
	assert_false(e.hand.has(plain), "unplayed cards do not stay")
	assert_eq(e.discard_pile.size(), 2)
	for card: CardData in e.discard_pile:
		assert_false(card.is_spored(), "spores fall off on the discard")
	# An empty hand discards nothing.
	e = K.engine([K.enemy(50)], [], _deck(10), [], rules)
	e.end_turn()
	assert_eq(K.count_events(e, T.HAND_DISCARDED), 0)
	assert_eq(e.hand.size(), rules.hand_size)
	# No per-turn draw cap: a draw effect replayed along a chain draws everything it asks for.
	var drawer: Array[CardData] = [K.card(0, [K.draw(4)]), K.card(1, [K.draw(4)]), K.card(2, [K.draw(4)])]
	e = K.engine([K.enemy(50)], drawer, _deck(30), [], rules)
	e.mana = 3
	for i: int in 3:
		e.play_card(0)
	assert_eq(e.hand.size(), 4 * (1 + 2 + 3), "every requested draw happens (the 3 drawers were played)")
	e = K.engine([K.enemy(50)], [K.card(0, [K.draw(9)])], _deck(3), [], rules)
	e.play_card(0)
	assert_eq(e.hand.size(), 3, "only the piles bound the draws")


## Rule: mana is a pool refilled to mana_per_turn every player turn (recorded right after the turn starts), unspent mana
## is lost, and any card can be sacrificed for a flat sacrifice_mana.
func test_mana_pool() -> void:
	var rules: CombatSettings = _rules(4, 2)
	var from_request: CombatEngine = CombatEngine.from_request(_request(_deck(14), [K.enemy(50)]), rules)
	assert_eq(from_request.mana, rules.mana_per_turn, "the first turn starts with a full pool")
	var cheap: CardData = K.card(0, [])
	var dear: CardData = K.card(5, [K.dmg(9)])
	var e: CombatEngine = K.engine([K.enemy(50)], [cheap, dear], _deck(10), [], rules)
	assert_true(e.can_sacrifice(0), "even a card the player could afford")
	assert_false(e.can_sacrifice(2), "out of range")
	assert_true(e.sacrifice_card(1))
	assert_true(e.sacrifice_card(0))
	assert_eq(e.mana, 2 * rules.sacrifice_mana, "a cost-0 and a cost-5 card give the same")
	assert_eq(e.discard_pile, [dear, cheap] as Array[CardData])
	assert_eq(e.sequence.entries.size(), 0)
	assert_eq(_amounts(e.event_log, CombatEvent.Type.CARD_SACRIFICED), [rules.sacrifice_mana, rules.sacrifice_mana] as Array[int])
	e.mana = 1
	e.witch.block = 2
	e.take_events()
	e.end_turn()
	var events: Array[CombatEvent] = e.take_events()
	assert_eq(_amounts(events, CombatEvent.Type.MANA_LOST), [1] as Array[int], "the unspent mana is discarded")
	assert_eq(e.mana, rules.mana_per_turn, "not carried over")
	var start: int = 0
	while events[start].type != CombatEvent.Type.PLAYER_TURN_STARTED:
		start += 1
	var turn_start: Array[CombatEvent] = events.slice(start)
	var T := CombatEvent.Type
	assert_eq(_types(turn_start, [T.PLAYER_TURN_STARTED, T.MANA_CHANGED, T.BLOCK_CLEARED, T.CARDS_DRAWN]),
		[T.PLAYER_TURN_STARTED, T.MANA_CHANGED, T.BLOCK_CLEARED, T.CARDS_DRAWN] as Array[CombatEvent.Type])
	assert_eq(_amounts(turn_start, T.MANA_CHANGED)[0], rules.mana_per_turn)
	for t: int in 3:
		e.mana = 0
		e.end_turn()
		assert_eq(e.mana, rules.mana_per_turn, "turn %d: an empty pool refills too" % e.turn)


## Rule: during the player turn, the turn ends by itself once no hand card is payable, counting leftover mana and
## sacrifices of the other cards; it then clears the sequence before the enemy turn. Switched off, the player ends it.
func test_turn_ends_by_itself_when_nothing_is_payable() -> void:
	var rules: CombatSettings = _rules(3, 1)
	var e: CombatEngine = K.engine([_foe()], [K.card(0, [K.dmg(1)])], [], [], rules)
	e.play_card(0)
	assert_eq(e.turn, 1, "switched off: the turn waits for the player")
	assert_eq(K.count_events(e, CombatEvent.Type.TURN_AUTO_ENDED), 0)
	# The last card played: the enemy acts, the sequence clears first, the next turn waits.
	e = K.auto_end(K.engine([_foe()], [K.card(0, [K.dmg(1)])], [], [], rules))
	var health: int = e.witch.health
	assert_true(e.play_card(0))
	assert_eq(e.turn, 2)
	assert_eq(e.phase, CombatEngine.Phase.PLAYER_TURN)
	assert_eq(e.witch.health, health - 1, "the enemy acted once")
	assert_eq(e.sequence.entries.size(), 0)
	var T := CombatEvent.Type
	assert_eq(_types(e.event_log, [T.TURN_AUTO_ENDED, T.SEQUENCE_CLEARED, T.ENEMY_TURN_STARTED]),
		[T.TURN_AUTO_ENDED, T.SEQUENCE_CLEARED, T.ENEMY_TURN_STARTED] as Array[CombatEvent.Type])
	# A sacrifice that could still pay for a card keeps the turn going.
	e = K.auto_end(K.engine([_foe()], [K.card(2, [K.dmg(1)]), K.card(3, [K.dmg(1)])], [], [], rules))
	e.mana = 2 - rules.sacrifice_mana
	assert_true(e.has_playable_card(), "mana + sacrificing the cost-3 card pays for the cost-2 card")
	assert_true(e.sacrifice_card(1))
	assert_eq(e.turn, 1)
	assert_true(e.play_card(0))
	assert_eq(e.turn, 2, "nothing left: the turn ended by itself")
	# Leftover mana counts; once nothing is payable even by sacrificing, the turn ends.
	var three: CardData = K.card(3, [K.dmg(1)])
	e = K.auto_end(K.engine([_foe()], [K.card(0, [K.dmg(1)]), three, K.card(5, [K.dmg(1)])], [], [], rules))
	e.mana = 3
	assert_true(e.play_card(0))
	assert_eq(e.turn, 1, "3 mana still pay for the cost-3 card")
	assert_true(e.play_card(e.hand.find(three)))
	assert_eq(e.turn, 2, "0 mana + 1 from a sacrifice cannot pay for the cost-5 card")
	assert_eq(K.count_events(e, CombatEvent.Type.TURN_AUTO_ENDED), 1)
	# "Even by sacrificing" counts only the OTHER cards: with two cost-5 cards, sacrificing one leaves
	# mana + sacrifice_mana = 4, which cannot pay for the other, so the turn ends (a check that also counted the
	# card's own sacrifice would wrongly keep it going).
	e = K.auto_end(K.engine([_foe()], [K.card(0, [K.dmg(1)]), K.card(5, [K.dmg(1)]), K.card(5, [K.dmg(1)])], [], [], rules))
	e.mana = 5 - rules.sacrifice_mana - 1
	assert_true(e.play_card(0))
	assert_eq(e.turn, 2, "sacrificing one cost-5 card cannot pay for the other")


## Rule: a turn that starts with nothing payable ends by itself, the refilled pool counts as payable, and bots never
## end a turn that already ended by itself.
func test_turn_starting_with_nothing_payable_ends_by_itself() -> void:
	var rules: CombatSettings = _rules(3, 1, 1)
	var e: CombatEngine = K.auto_end(K.engine([_foe()], [K.card(0, [K.dmg(1)]), K.card(5, [K.dmg(1)])], [], [], rules))
	e.play_card(0)
	assert_eq(e.turn, 3, "turn 1 ended after the play, turn 2 started with only the cost-5 card and ended too")
	assert_eq(K.count_events(e, CombatEvent.Type.TURN_AUTO_ENDED), 2)
	assert_eq(e.phase, CombatEngine.Phase.PLAYER_TURN, "turn 3 waits for the player")
	e = K.auto_end(K.engine([_foe()], [K.card(3, [K.dmg(1)])], [], [], rules))
	e.end_turn()
	assert_eq(e.turn, 2)
	assert_eq(e.mana, rules.mana_per_turn)
	assert_eq(K.count_events(e, CombatEvent.Type.TURN_AUTO_ENDED), 0, "the refilled pool pays for the cost-3 card")
	for policy: CombatBot.Policy in [CombatBot.Policy.GREEDY, CombatBot.Policy.RANDOM, CombatBot.Policy.STRONG]:
		e = K.auto_end(K.engine([_foe()], [K.card(0, [K.dmg(1)])], [K.card(0, [K.dmg(1)])]))
		var health: int = e.witch.health
		CombatBot.new(policy, 5).play_turn(e)
		assert_eq(e.witch.health, health - 1, "%s: the enemy acted exactly once" % CombatBot.Policy.keys()[policy])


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


## Rule: each enemy's intent follows its action loop, and enemies act front to back.
func test_enemies_follow_their_action_loop_front_to_back() -> void:
	var a1: EnemyActionData = K.action([K.dmg(1)], R.OPPONENT_FRONT, "One")
	var a2: EnemyActionData = K.action([K.dmg(2)], R.OPPONENT_FRONT, "Two")
	var back: EnemyActionData = K.action([K.dmg(1)], R.OPPONENT_FRONT, "BackAct")
	var e: CombatEngine = K.engine([K.enemy(50, [a1, a2], "F"), K.enemy(50, [back], "B")])
	var health: int = e.witch.health
	assert_eq(e.get_intent(e.enemies[0]), a1)
	e.end_turn()
	assert_eq(e.get_intent(e.enemies[0]), a2)
	e.end_turn()
	assert_eq(e.get_intent(e.enemies[0]), a1, "loops")
	assert_eq(e.witch.health, health - (1 + 1) - (2 + 1))
	var acted: Array[String] = []
	for ev: CombatEvent in e.event_log:
		if ev.type == CombatEvent.Type.ACTIVATION:
			acted.append(ev.action.display_name)
	assert_eq(acted, ["One", "BackAct", "Two", "BackAct"] as Array[String])


## Rule: the fight is won as soon as every enemy is dead, even mid-replay (the rest of the replay is skipped), and lost
## when the witch dies on the enemy turn (later enemies do not act); after the end nothing can be done. The result
## reports the outcome, turns and health.
func test_fight_end() -> void:
	var extra: CardData = K.card(0, [K.dmg(5)])
	var e: CombatEngine = K.engine([K.enemy(10)])
	var health: int = e.witch.health
	e.end_turn()
	e.hand = [K.card(0, [K.dmg(4)]), K.card(1, [K.blk(5)]), K.card(2, [K.dmg(10)]), extra] as Array[CardData]
	e.mana = 3
	e.play_card(0)
	e.play_card(0)
	assert_eq(e.witch.block, 5)
	assert_false(e.is_over())
	e.play_card(0)
	assert_eq(e.outcome, CombatEngine.Outcome.WON, "the replayed 4 then the new 10 kill it")
	assert_eq(e.witch.block, 5, "the block card did not replay after the killing blow")
	var result: CombatResult = e.make_result()
	assert_true(result.won)
	assert_eq(result.turns, 2)
	assert_eq(result.health, health)
	assert_eq(e.hand, [extra] as Array[CardData])
	assert_false(e.can_play(0))
	assert_false(e.sacrifice_card(0))
	assert_eq(e.legal_actions().size(), 0)
	e.end_turn()
	assert_eq(e.turn, 2, "no turn after the fight is over")
	var hit: EnemyActionData = K.action([K.dmg(health + 10)])
	e = K.engine([K.enemy(10, [hit], "A"), K.enemy(10, [hit], "B")])
	e.end_turn()
	assert_eq(e.outcome, CombatEngine.Outcome.LOST)
	assert_eq(K.count_events(e, CombatEvent.Type.ACTIVATION), 1, "the second enemy never acted")
	assert_false(e.make_result().won)


# Safety nets: hold for any design ----------------------------------------------------------------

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
	assert_eq(copy.hand.size(), e.settings.hand_size)
	assert_eq(copy.mana, start_mana)
	copy.end_turn()
	assert_eq(e.turn, 1)
	assert_eq(copy.turn, 2)
	var a: CombatEngine = CombatEngine.from_request(req, CombatSettings.new())
	var b: CombatEngine = a.clone()
	a.end_turn()
	b.end_turn()
	assert_eq(a.hand, b.hand, "same rng state gives same draws")
