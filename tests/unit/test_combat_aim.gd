extends GutTest
## Chain aim (PRD dream-deck, owner option A "everything follows"): every play may aim at a living enemy and the
## whole replay of that play hits it. One broad test per rule on in-memory fixtures (combat_test_kit.gd).

const K = preload("res://tests/support/combat_test_kit.gd")
const R = Targeting.Rule


func _idle(hp: int, title: String) -> EnemyData:
	return K.enemy(hp, [], title)


func _engine(foes: Array[EnemyData], hand: Array[CardData]) -> CombatEngine:
	var s := CombatSettings.new()
	s.allow_same_cost = true
	var e: CombatEngine = K.engine(foes, hand, [], [], s)
	e.mana = 99
	return e


func _healths(e: CombatEngine) -> Array[int]:
	var out: Array[int] = []
	for foe: Combatant in e.enemies:
		out.append(foe.health)
	return out


## Rule: the aim starts on the front enemy; aiming a play at a back enemy makes the WHOLE replay (earlier cards
## included) hit it; a play that does not aim keeps the aim, also across turns; Sweep still hits everyone and self
## effects stay on the witch.
func test_the_whole_replay_follows_the_aim() -> void:
	var hit: CardData = K.card(0, [K.dmg(2)], R.OPPONENT_FRONT, "Hit")
	var guard: CardData = K.card(0, [K.blk(3)], R.SELF, "Guard")
	var swept: CardData = K.card(0, [K.dmg(1)], R.OPPONENT_FRONT, "Swept")
	swept.sweep = true
	var e: CombatEngine = _engine([_idle(30, "A"), _idle(30, "B"), _idle(30, "C")], [hit, hit, guard, swept, hit])
	assert_eq(e.aim, e.enemies[0], "the first aim is the front enemy")
	var a: Combatant = e.enemies[0]
	var c: Combatant = e.enemies[2]
	assert_true(e.play_card(0))
	assert_eq(_healths(e), [28, 30, 30] as Array[int])
	assert_true(e.play_card(0, c), "aim the second play at the back enemy")
	assert_eq(_healths(e), [28, 30, 26] as Array[int], "the replayed first card follows the aim too")
	assert_eq(e.aim, c)
	var played: CombatEvent = e.event_log.filter(func(ev: CombatEvent) -> bool: return ev.type == CombatEvent.Type.CARD_PLAYED).back()
	assert_eq(played.target, c, "CARD_PLAYED carries the play's target")
	assert_eq(K.count_events(e, CombatEvent.Type.AIM_CHANGED), 2, "one at the fight start, one for the new aim")
	assert_true(e.play_card(0), "a self card played without aiming")
	assert_eq(_healths(e), [28, 30, 22] as Array[int], "not aiming keeps the aim")
	assert_eq(e.witch.block, 3, "self effects stay on the witch")
	assert_true(e.play_card(0, a), "an aimed Sweep card re-aims the replay of the earlier cards (self cards re-aim too, see the Lull test)")
	assert_eq(_healths(e), [23, 29, 21] as Array[int], "two hits and the swept 1 on A, the swept 1 on B and C")
	e.end_turn()
	e.mana = 99
	e.hand = [hit] as Array[CardData]
	assert_eq(e.aim, a, "the aim persists into the next turn")
	assert_true(e.play_card(0))
	assert_eq(_healths(e), [21, 29, 21] as Array[int])


## Rule: statuses follow the aim: a Sleep at the front of the chain is applied again to each newly aimed enemy.
func test_a_status_at_the_front_of_the_chain_spreads_with_the_aim() -> void:
	var lull: CardData = K.card(0, [K.sleep_fx()], R.OPPONENT_FRONT, "Lull")
	var nudge: CardData = K.card(0, [K.blk(1)], R.SELF, "Nudge")
	var e: CombatEngine = _engine([_idle(30, "A"), _idle(30, "B"), _idle(30, "C")], [lull, nudge, nudge])
	e.play_card(0)
	e.play_card(0, e.enemies[1])
	e.play_card(0, e.enemies[2])
	for foe: Combatant in e.enemies:
		assert_true(foe.is_asleep(), "%s sleeps" % foe.display_name)


## Rule: when the aimed enemy dies (also mid-replay) the rest of the replay hits the front enemy and the aim moves
## there (AIM_CHANGED); a dead enemy, the witch or a stranger is not a legal target.
func test_a_dead_aim_falls_back_to_the_front_enemy() -> void:
	var hit: CardData = K.card(0, [K.dmg(5)], R.OPPONENT_FRONT, "Hit")
	var e: CombatEngine = _engine([_idle(30, "A"), _idle(30, "B"), _idle(8, "C")], [hit, hit, hit])
	var a: Combatant = e.enemies[0]
	var c: Combatant = e.enemies[2]
	e.play_card(0)
	e.play_card(0, c)
	# Replay: hit 1 on C (8 -> 3), hit 2 kills C, nothing left to hit.
	assert_false(c.is_alive())
	assert_eq(e.aim, a, "the aim moved to the front enemy")
	assert_eq(K.count_events(e, CombatEvent.Type.AIM_CHANGED), 3, "start, aim at C, fallback after C died")
	assert_eq(_healths(e), [25, 30] as Array[int])
	assert_false(e.play_card(0, c), "a dead enemy cannot be aimed at")
	assert_false(e.play_card(0, e.witch), "the witch cannot be aimed at")
	assert_false(e.can_aim(Combatant.make_witch(1, 1)))
	assert_eq(e.hand.size(), 1, "refused plays leave the hand alone")
	var killer: CardData = K.card(0, [K.dmg(10)], R.OPPONENT_FRONT, "Killer")
	var e2: CombatEngine = _engine([_idle(30, "A"), _idle(12, "B")], [killer, hit])
	e2.play_card(0)
	e2.play_card(0, e2.enemies[1])
	# Replay on B: the 10 leaves 2, the 5 kills it.
	assert_eq(_healths(e2), [20] as Array[int])
	var e3: CombatEngine = _engine([_idle(30, "A"), _idle(12, "B")], [hit, killer])
	e3.play_card(0)
	e3.play_card(0, e3.enemies[1])
	# Replay aimed at B: the 5 (12 -> 7), then the 10 kills it.
	assert_eq(_healths(e3), [25] as Array[int], "only the first play hit A")
	var e4: CombatEngine = _engine([_idle(30, "A"), _idle(4, "B")], [hit, hit, hit])
	e4.play_card(0)
	e4.play_card(0)
	e4.play_card(0, e4.enemies[1])
	# A took 5 + 10; the replay aimed at B: the first hit kills B, the next two fall back to A.
	assert_eq(_healths(e4), [5] as Array[int], "after B dies mid-replay the rest hits the front enemy")


## Rule: legal_actions offers one PLAY per playable card that keeps the aim, plus one PLAY aimed at each other living
## enemy only for cards that hit a single enemy (no aim for self cards or Sweep cards, even inside a chain of hits).
func test_legal_actions_offer_aimed_plays_only_when_useful() -> void:
	var hit: CardData = K.card(0, [K.dmg(2)], R.OPPONENT_FRONT, "Hit")
	var guard: CardData = K.card(0, [K.blk(3)], R.SELF, "Guard")
	var swept: CardData = K.card(0, [K.dmg(1)], R.OPPONENT_FRONT, "Swept")
	swept.sweep = true
	var e: CombatEngine = _engine([_idle(30, "A"), _idle(30, "B"), _idle(30, "C")], [guard, swept, hit])
	var plays: Dictionary[CardData, Array] = {}
	for action: CombatAction in e.legal_actions():
		if action.type == CombatAction.Type.PLAY:
			if not plays.has(e.hand[action.hand_index]):
				plays[e.hand[action.hand_index]] = []
			plays[e.hand[action.hand_index]].append(action.target)
	assert_eq(plays[guard], [null], "a self card on an empty sequence: no aim")
	assert_eq(plays[swept], [null], "a Sweep card: no aim")
	assert_eq(plays[hit], [null, e.enemies[1], e.enemies[2]], "keep the aim, or aim at each other enemy")
	e.play_card(2)
	var guard_targets: Array = []
	for action: CombatAction in e.legal_actions():
		if action.type == CombatAction.Type.PLAY and e.hand[action.hand_index] == guard:
			guard_targets.append(action.target)
	assert_eq(guard_targets, [null], "a self card extending a chain with a hit just plays: no aim")
	var preview: PlayOutcomePreview = e.preview_play_outcome(e.hand.find(guard), e.enemies[2])
	assert_eq(preview.target, e.enemies[2])
	assert_eq(preview.outcome_for(e.enemies[2]).health_lost, 2, "the preview aims the clone")
	assert_eq(e.aim, e.enemies[0], "the preview leaves the real aim alone")
	assert_null(e.preview_play_outcome(0, e.witch), "an illegal target gives no preview")
