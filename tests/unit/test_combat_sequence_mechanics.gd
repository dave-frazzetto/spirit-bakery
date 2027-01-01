extends GutTest
## Sequence mechanics of the Dreams card pool (SDD 6 FR-15..FR-19, FR-28): chain cost, Moon-phase, Ethereal exile,
## Fits anywhere, dynamic cost (R.E.M.), the Moonrise discount and live costs. In-memory cards from
## combat_test_kit.gd; expected numbers come from the fixture values in each test.

const K = preload("res://tests/support/combat_test_kit.gd")
const R = Targeting.Rule
const C = CardEffect.Counter
const Combo = SequenceTracker.Combination


## The meter's own gain is off unless a test asks for it ([param per_resolution]): Moonlight is set by hand here, so
## Moon-phase payments read plainly.
func _ladder(per_resolution: int = 0) -> CombatSettings:
	var s := CombatSettings.new()
	s.allow_same_cost = false
	s.allow_same_kind = false
	s.allow_descending = false
	s.moonlight_per_resolution = per_resolution
	s.moonlight_cap = 0
	return s


func _engine(hand: Array[CardData], mana: int = 99, foes: Array[EnemyData] = [], settings: CombatSettings = null) -> CombatEngine:
	var enemies: Array[EnemyData] = foes.duplicate()
	if enemies.is_empty():
		enemies.append(K.enemy(1000))
	var e: CombatEngine = K.engine(enemies, hand, [], [], settings if settings != null else _ladder())
	e.mana = mana
	return e


func _filler(cost: int, title: String = "") -> CardData:
	return K.card(cost, [], R.SELF, title if title != "" else "Filler%d" % cost)


func _moon_phase(cost: int, effects: Array[CardEffect] = [], pay: int = 2) -> CardData:
	var c: CardData = K.card(cost, effects, R.OPPONENT_FRONT, "Phase%d" % cost)
	c.moon_phase = true
	c.moon_phase_cost = pay
	return c


func _ethereal(cost: int, effects: Array[CardEffect] = []) -> CardData:
	var c: CardData = K.card(cost, effects, R.SELF, "Ethereal%d" % cost)
	c.ethereal = true
	return c


func _fits_anywhere() -> CardData:
	var c: CardData = K.card(0, [], R.SELF, "Instinct")
	c.ethereal = true
	c.fits_anywhere = true
	return c


func _dynamic(effects: Array[CardEffect] = []) -> CardData:
	var c: CardData = K.card(1, effects, R.OPPONENT_FRONT, "REM")
	c.dynamic_cost = true
	return c


func _moonrise(cost: int = 2) -> CardData:
	return K.card(cost, [K.discount(1)], R.SELF, "Moonrise")


func _of_type(events: Array[CombatEvent], type: CombatEvent.Type) -> Array[CombatEvent]:
	var out: Array[CombatEvent] = []
	for ev: CombatEvent in events:
		if ev.type == type:
			out.append(ev)
	return out


func _index_of_type(events: Array[CombatEvent], type: CombatEvent.Type) -> int:
	for i: int in events.size():
		if events[i].type == type:
			return i
	return -1


func _enemy_hits(events: Array[CombatEvent]) -> Array[int]:
	var out: Array[int] = []
	for ev: CombatEvent in events:
		if ev.type == CombatEvent.Type.DAMAGE and ev.target != null and not ev.target.is_witch:
			out.append(ev.amount + ev.blocked)
	return out


#region Plain links
func test_a_card_links_only_at_cost_plus_one() -> void:
	var one: CardData = _filler(1)
	var e: CombatEngine = _engine([one, _filler(2), _filler(2), _filler(4)])
	e.play_card(0)
	assert_eq(e.preview_play(e.hand[0]), CombatEngine.PlayPreview.EXTEND, "cost 2 after cost 1 links")
	assert_eq(e.preview_play(e.hand[2]), CombatEngine.PlayPreview.BREAK, "cost 4 after cost 1 breaks")
	e.play_card(0)
	assert_eq(e.preview_play(e.hand[0]), CombatEngine.PlayPreview.BREAK, "same cost breaks")
#endregion


#region Moon-phase
func test_moon_phase_lets_a_card_of_any_cost_follow() -> void:
	var phase: CardData = _moon_phase(2)
	var cheap: CardData = _filler(1)
	var e: CombatEngine = _engine([phase, cheap])
	e.gain_moonlight(phase.moon_phase_cost)
	e.play_card(0)
	assert_eq(e.preview_play(cheap), CombatEngine.PlayPreview.EXTEND)
	assert_true(e.preview_combinations(cheap).has(Combo.MOON_PHASE))
	e.play_card(0)
	assert_eq(e.sequence.entries.size(), 2, "the cheaper card linked")
	assert_eq(e.moonlight(), 0, "the Moon-phase card paid its cost")


func test_moon_phase_card_itself_must_link() -> void:
	var e: CombatEngine = _engine([_filler(1), _moon_phase(3)])
	e.play_card(0)
	assert_eq(e.preview_play(e.hand[0]), CombatEngine.PlayPreview.BREAK, "forward only: the Moon-phase card needs cost + 1")


func test_moon_phase_pays_once_at_play_time_and_replays_do_not_charge_again() -> void:
	var phase: CardData = _moon_phase(1)
	var e: CombatEngine = _engine([phase, _filler(5), _filler(6)])
	var start: int = phase.moon_phase_cost * 5
	e.gain_moonlight(start)
	e.play_card(0)
	assert_eq(e.moonlight(), start, "no follower yet: nothing paid")
	e.play_card(0)
	assert_eq(e.moonlight(), start - phase.moon_phase_cost, "paid when the follower was played")
	e.play_card(0)
	assert_eq(e.moonlight(), start - phase.moon_phase_cost, "the third card links to the second: nothing more to pay")
	assert_eq(e.sequence.entries.size(), 3, "the link held")


func test_moon_phase_is_paid_before_anything_resolves() -> void:
	var phase: CardData = _moon_phase(1, [K.frail_fx(1)])
	var e: CombatEngine = _engine([phase, _filler(5)])
	e.gain_moonlight(phase.moon_phase_cost)
	e.play_card(0)
	e.take_events()
	e.play_card(0)
	var events: Array[CombatEvent] = e.take_events()
	var paid_at: int = -1
	var activated_at: int = _index_of_type(events, CombatEvent.Type.ACTIVATION)
	for i: int in events.size():
		if events[i].type == CombatEvent.Type.STATUS_CHANGED and events[i].status is MoonlightStatus:
			paid_at = i
	assert_gt(paid_at, -1, "Moonlight was paid")
	assert_lt(paid_at, activated_at, "paid before the first resolution of the replay")


func test_short_moon_phase_breaks_with_no_replay_and_the_card_starts_alone() -> void:
	var phase: CardData = _moon_phase(1, [K.dmg(2)])
	var hitter: CardData = K.card(4, [K.dmg(3)])
	var e: CombatEngine = _engine([phase, hitter])
	var start: int = phase.moon_phase_cost - 1
	e.gain_moonlight(start)
	e.play_card(0)
	e.take_events()
	var free_before: int = e.moonlight()
	assert_eq(e.preview_play(e.hand[0]), CombatEngine.PlayPreview.BREAK, "the preview says it breaks")
	assert_true(e.moon_phase_short(e.hand[0]))
	assert_true(e.preview_combinations(e.hand[0]).is_empty())
	assert_false(e.preview_play_outcome(0).extends_sequence)
	assert_true(e.play_card(0), "playing with too little Moonlight is legal")
	var events: Array[CombatEvent] = e.take_events()
	assert_eq(_of_type(events, CombatEvent.Type.MOON_PHASE_FIZZLED).size(), 1)
	var expected: int = free_before + e.settings.moonlight_per_resolution
	if e.settings.moonlight_cap > 0:
		expected = mini(expected, e.settings.moonlight_cap)
	assert_eq(e.moonlight(), expected,
			"nothing spent, the break kept the free Moonlight and the new card added its own")
	assert_eq(_enemy_hits(events), [3] as Array[int], "only the new card resolved, once: the old sequence did not replay")
	assert_eq(e.sequence.entries.size(), 1, "the card started a sequence of its own")
	assert_eq(e.discard_pile.size(), 1, "the Moon-phase card was discarded")


func test_moon_phase_preview_extends_when_the_moonlight_is_there() -> void:
	var phase: CardData = _moon_phase(1)
	var e: CombatEngine = _engine([phase, _filler(4)])
	e.play_card(0)
	assert_eq(e.preview_play(e.hand[0]), CombatEngine.PlayPreview.BREAK, "no Moonlight")
	e.gain_moonlight(phase.moon_phase_cost)
	assert_eq(e.preview_play(e.hand[0]), CombatEngine.PlayPreview.EXTEND)
	assert_true(e.preview_play_outcome(0).extends_sequence)


## PRD moonlight-currency FR-6: the Moonlight is charged only when Moon-phase is the sole link; a card that links by
## itself (a cost step, Fits anywhere, R.E.M.) follows for free, even with an empty pool.
func test_moon_phase_costs_nothing_when_the_card_links_by_itself() -> void:
	var phase: CardData = _moon_phase(1)
	var e: CombatEngine = _engine([phase, _filler(2)])
	e.play_card(0)
	assert_false(e.sequence.links_only_by_moon_phase(e.hand[0]), "cost 2 after cost 1 links by the ladder")
	assert_eq(e.preview_play(e.hand[0]), CombatEngine.PlayPreview.EXTEND, "no Moonlight needed")
	e.play_card(0)
	assert_eq(e.sequence.entries.size(), 2, "the link held")
	assert_eq(K.count_events(e, CombatEvent.Type.MOON_PHASE_FIZZLED), 0)
	e = _engine([phase, _filler(2)])
	e.gain_moonlight(phase.moon_phase_cost + 1)
	e.play_card(0)
	e.play_card(0)
	assert_eq(e.moonlight(), phase.moon_phase_cost + 1, "nothing was paid")
	e = _engine([phase, _fits_anywhere()])
	e.play_card(0)
	assert_eq(e.preview_play(e.hand[0]), CombatEngine.PlayPreview.EXTEND, "Fits anywhere links by itself")
	e = _engine([phase, _dynamic()])
	e.play_card(0)
	assert_eq(e.preview_play(e.hand[0]), CombatEngine.PlayPreview.EXTEND, "so does a dynamic cost card")
	e.play_card(0)
	assert_eq(e.moonlight(), 0)


func test_moon_phase_is_the_sole_link_only_when_nothing_else_fits() -> void:
	var phase: CardData = _moon_phase(1)
	var e: CombatEngine = _engine([phase, _filler(4), _filler(2)])
	e.play_card(0)
	assert_true(e.sequence.links_only_by_moon_phase(e.hand[0]), "cost 4 after cost 1: only Moon-phase links it")
	assert_false(e.sequence.links_only_by_moon_phase(e.hand[1]), "cost 2 links by the ladder as well")
#endregion


#region Ethereal
func test_ethereal_resolves_once() -> void:
	var ghost: CardData = _ethereal(0)
	var per: int = 1
	var e: CombatEngine = _engine([ghost, _filler(1), _filler(2)], 99, [], _ladder(per))
	e.play_card(0)
	e.play_card(0)
	e.play_card(0)
	assert_eq(e.moonlight(), per * (1 + 1 + 2), "it fills the meter once, not on the two replays")
	var activations: int = 0
	for ev: CombatEvent in _of_type(e.event_log, CombatEvent.Type.ACTIVATION):
		if ev.entry != null and ev.entry.card == ghost:
			activations += 1
	assert_eq(activations, 1)
	assert_eq(e.sequence.entries[0].times_resolved, 1)


func test_ethereal_counts_as_a_link_for_position_and_sequence_cards() -> void:
	var ghost: CardData = _ethereal(0)
	var guard: BlockEffect = K.blk(0)
	guard.bonus_per = C.SEQUENCE_CARD
	guard.bonus_amount = 1
	var counter: CardData = K.card(1, [K.multi_hit(2, C.SEQUENCE_POSITION), guard])
	var e: CombatEngine = _engine([ghost, counter])
	e.play_card(0)
	e.take_events()
	e.play_card(0)
	var hits: Array[int] = _enemy_hits(e.take_events())
	assert_eq(hits.size(), 1 + 2, "position 2 (the Ethereal card is position 1): 1 + 2 hits")
	assert_eq(e.witch.block, 2, "2 cards in the sequence")


func test_ethereal_is_exiled_when_the_sequence_breaks() -> void:
	var ghost: CardData = _ethereal(0)
	var e: CombatEngine = _engine([ghost, _filler(3)])
	e.play_card(0)
	e.take_events()
	e.play_card(0)
	var events: Array[CombatEvent] = e.take_events()
	assert_eq(e.exile_pile, [ghost] as Array[CardData])
	assert_false(e.discard_pile.has(ghost))
	var exiled: Array[CombatEvent] = _of_type(events, CombatEvent.Type.CARDS_EXILED)
	assert_eq(exiled.size(), 1)
	assert_eq(exiled[0].amount, 1)
	assert_gt(_index_of_type(events, CombatEvent.Type.CARDS_EXILED), _index_of_type(events, CombatEvent.Type.SEQUENCE_BROKEN))


func test_ethereal_is_exiled_when_the_sequence_clears() -> void:
	var ghost: CardData = _ethereal(0)
	var e: CombatEngine = _engine([ghost, _filler(1)])
	e.play_card(0)
	e.play_card(0)
	e.end_turn()
	assert_eq(e.exile_pile, [ghost] as Array[CardData])
	assert_eq(K.cards_in_fight(e), 2, "no card lost")
	assert_false(e.hand.has(ghost) or e.draw_pile.has(ghost), "an exiled card never comes back this fight")


func test_ethereal_sacrificed_or_discarded_from_hand_goes_to_the_discard_pile() -> void:
	var a: CardData = _ethereal(0)
	var b: CardData = _ethereal(0)
	var e: CombatEngine = _engine([a, b])
	e.sacrifice_card(0)
	assert_true(e.discard_pile.has(a), "sacrificed: discarded")
	e.end_turn()
	assert_true(e.discard_pile.has(b) or e.hand.has(b), "discarded with the hand (maybe redrawn)")
	assert_true(e.exile_pile.is_empty())
#endregion


#region Fits anywhere
func test_fits_anywhere_links_after_any_card_then_counts_as_cost_zero() -> void:
	var instinct: CardData = _fits_anywhere()
	var e: CombatEngine = _engine([_filler(2), instinct, _filler(3), _filler(1)])
	e.play_card(0)
	assert_eq(e.preview_play(instinct), CombatEngine.PlayPreview.EXTEND)
	assert_true(e.preview_combinations(instinct).has(Combo.FITS_ANYWHERE))
	e.play_card(0)
	assert_eq(e.sequence.entries[1].cost, 0, "chain cost 0")
	assert_eq(e.preview_play(e.hand[0]), CombatEngine.PlayPreview.BREAK, "cost 3 does not follow it")
	assert_eq(e.preview_play(e.hand[1]), CombatEngine.PlayPreview.EXTEND, "cost 1 follows it")
#endregion


#region Dynamic cost (R.E.M.)
func test_dynamic_cost_is_previous_chain_cost_plus_one() -> void:
	var rem: CardData = _dynamic()
	var e: CombatEngine = _engine([rem, _filler(2)])
	assert_eq(e.live_cost(rem), 0, "first card of a sequence costs 0")
	e.play_card(1)
	assert_eq(e.live_cost(rem), 3, "after a 2-cost card it costs 3")
	assert_eq(e.preview_play(rem), CombatEngine.PlayPreview.EXTEND)
	assert_true(e.preview_combinations(rem).has(Combo.FOLLOWS_CHAIN), "always links")
	var mana_before: int = e.mana
	e.play_card(0)
	assert_eq(mana_before - e.mana, 3)
	assert_eq(e.sequence.entries[1].cost, 3, "chain cost fixed on entry")
	assert_eq(e.sequence.entries[1].mana_paid, 3)


func test_dynamic_cost_opens_a_sequence_at_zero() -> void:
	var e: CombatEngine = _engine([_dynamic(), _filler(1), _dynamic()])
	var mana_before: int = e.mana
	e.play_card(0)
	assert_eq(e.mana, mana_before, "free as the first card")
	assert_eq(e.sequence.entries[0].cost, 0, "chain cost 0")
	assert_eq(e.live_cost(e.hand[1]), 1, "a second one costs 1")
	assert_eq(e.preview_play(e.hand[0]), CombatEngine.PlayPreview.EXTEND, "a 1-cost card follows")
	e.play_card(0)
	assert_eq(e.sequence.entries.size(), 2)


func test_dynamic_cost_after_fits_anywhere_is_one() -> void:
	var rem: CardData = _dynamic()
	var e: CombatEngine = _engine([_filler(3), _fits_anywhere(), rem])
	e.play_card(0)
	e.play_card(0)
	assert_eq(e.live_cost(rem), 1)


func test_dynamic_card_hits_position_plus_one_times() -> void:
	var per_hit: int = 4
	var rem: CardData = _dynamic([K.multi_hit(per_hit, C.SEQUENCE_POSITION)])
	var e: CombatEngine = _engine([_filler(1), _filler(2), rem])
	e.play_card(0)
	e.play_card(0)
	e.take_events()
	assert_eq(e.live_cost(rem), 3)
	e.play_card(0)
	var hits: Array[int] = _enemy_hits(e.take_events())
	assert_eq(hits.size(), 3 + 1, "3rd card: 4 hits")
	for hit: int in hits:
		assert_eq(hit, per_hit)
#endregion


#region Moonrise discount
func test_discount_is_set_not_stacked() -> void:
	var double: CardData = K.card(1, [K.discount(1), K.discount(1)], R.SELF, "Double")
	var e: CombatEngine = _engine([double])
	e.play_card(0)
	assert_eq(e.cost_discount, 1)
	assert_eq(_of_type(e.event_log, CombatEvent.Type.DISCOUNT_CHANGED).back().amount, 1)


func test_discount_is_used_by_the_next_play_and_not_reset_by_replays() -> void:
	var rise: CardData = _moonrise(2)
	var three: CardData = _filler(3)
	var e: CombatEngine = _engine([rise, three])
	e.play_card(0)
	assert_eq(e.live_cost(three), 2)
	var mana_before: int = e.mana
	e.play_card(0)
	assert_eq(mana_before - e.mana, 2, "paid one less")
	assert_eq(e.cost_discount, 0, "used up; Moonrise's replay did not set it again")
	assert_eq(e.sequence.entries[1].cost, 3, "the chain cost is not discounted")


func test_discount_is_used_by_a_zero_cost_or_breaking_play() -> void:
	var e: CombatEngine = _engine([_moonrise(), _filler(0)])
	e.play_card(0)
	e.play_card(0)
	assert_eq(e.cost_discount, 0, "a 0-cost play (breaking, too) uses it up")
	var e2: CombatEngine = _engine([_moonrise(), _filler(5)])
	e2.play_card(0)
	e2.play_card(0)
	assert_eq(e2.cost_discount, 0, "a breaking play uses it up")


func test_discount_survives_a_sacrifice_and_is_lost_at_end_of_turn() -> void:
	var e: CombatEngine = _engine([_moonrise(), _filler(4)])
	e.play_card(0)
	e.sacrifice_card(0)
	assert_eq(e.cost_discount, 1, "a sacrifice does not use it")
	e.take_events()
	e.end_turn()
	assert_eq(e.cost_discount, 0)
	assert_eq(_of_type(e.take_events(), CombatEvent.Type.DISCOUNT_CHANGED).size(), 1)


func test_discount_lowers_dynamic_mana_but_not_its_chain_cost() -> void:
	var rem: CardData = _dynamic()
	var e: CombatEngine = _engine([_moonrise(2), rem])
	e.play_card(0)
	assert_eq(e.live_cost(rem), 3 - 1)
	e.play_card(0)
	assert_eq(e.sequence.entries[1].cost, 3)
	assert_eq(e.sequence.entries[1].mana_paid, 2)


func test_playable_check_and_auto_end_use_the_live_cost() -> void:
	var big: CardData = _filler(3)
	var rise: CardData = K.card(1, [K.discount(1)], R.SELF, "Rise1")
	var e: CombatEngine = K.auto_end(_engine([rise, big], 3))
	e.play_card(0)
	assert_eq(e.mana, 2)
	assert_true(e.has_playable_card(), "3 - 1 discount = 2: playable")
	assert_eq(e.phase, CombatEngine.Phase.PLAYER_TURN, "the turn did not end by itself")
	assert_eq(e.turn, 1)
	var plain: CombatEngine = _engine([big], 2)
	assert_false(plain.has_playable_card(), "without the discount it is not")
#endregion


#region Preview, clone and bots
func test_clone_copies_discount_exile_and_chain_costs() -> void:
	var ghost: CardData = _ethereal(0)
	var e: CombatEngine = _engine([ghost, _filler(4), _fits_anywhere(), _moonrise(1)])
	e.play_card(0)
	e.play_card(0)  # breaks: the Ethereal card is exiled
	e.play_card(0)  # Fits anywhere after 4: chain cost 0
	e.play_card(0)  # Moonrise (1) links after it and sets the discount
	var copy: CombatEngine = e.clone()
	assert_eq(copy.cost_discount, e.cost_discount)
	assert_eq(copy.cost_discount, 1)
	assert_eq(copy.exile_pile, e.exile_pile)
	assert_eq(copy.sequence.entries.size(), e.sequence.entries.size())
	for i: int in e.sequence.entries.size():
		assert_eq(copy.sequence.entries[i].cost, e.sequence.entries[i].cost)
		assert_eq(copy.sequence.entries[i].mana_paid, e.sequence.entries[i].mana_paid)
		assert_eq(copy.sequence.entries[i].times_resolved, e.sequence.entries[i].times_resolved)


func test_greedy_bot_finds_the_zero_one_two_chain() -> void:
	var c0: CardData = K.card(0, [K.dmg(1)], R.OPPONENT_FRONT, "Zero")
	var c1: CardData = K.card(1, [K.dmg(1)], R.OPPONENT_FRONT, "One")
	var c2: CardData = K.card(2, [K.dmg(1)], R.OPPONENT_FRONT, "Two")
	var e: CombatEngine = _engine([c2, c0, c1], 3)
	var plan: Dictionary = CombatBot.new().next_plan(e)
	assert_eq(plan["plays"], [c0, c1, c2] as Array[CardData])
#endregion
