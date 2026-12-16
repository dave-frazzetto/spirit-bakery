extends GutTest
## Moonlight as a per-turn currency (PRD moonlight-currency): no passive bonus, a generic spend gate that pays on every
## resolution it can afford, if_paid / paid_bonus effects after it, spend all + SPENT, the new effects. In-memory cards from
## combat_test_kit.gd; every expected number is derived from the fixture values in the test.

const K = preload("res://tests/support/combat_test_kit.gd")
const R = Targeting.Rule
const C = CardEffect.Counter


func _ladder() -> CombatSettings:
	var s := CombatSettings.new()
	s.allow_same_cost = false
	s.allow_same_kind = false
	s.allow_descending = false
	return s


func _engine(foes: Array[EnemyData], hand: Array[CardData], settings: CombatSettings = null, draw_pile: Array[CardData] = []) -> CombatEngine:
	var e: CombatEngine = K.engine(foes, hand, draw_pile, [], settings if settings != null else _ladder())
	e.mana = 99
	return e


func _idle(hp: int = 1000) -> EnemyData:
	return K.enemy(hp)


func _filler(cost: int) -> CardData:
	return K.card(cost, [], R.SELF, "Filler%d" % cost)


## Health lost per DAMAGE event in [param events] (only hits on enemies).
func _enemy_hits(events: Array[CombatEvent]) -> Array[int]:
	var out: Array[int] = []
	for ev: CombatEvent in events:
		if ev.type == CombatEvent.Type.DAMAGE and ev.target != null and not ev.target.is_witch:
			out.append(ev.amount + ev.blocked)
	return out


func _of_type(events: Array[CombatEvent], type: CombatEvent.Type) -> Array[CombatEvent]:
	var out: Array[CombatEvent] = []
	for ev: CombatEvent in events:
		if ev.type == type:
			out.append(ev)
	return out


## A generator (cost 0) feeding [param spender] (cost 1) and two fillers (cost 2, 3): the spender resolves on every play
## after its own, and the generator refills the pool on each of them.
func _feed(gain: int, spender: CardData) -> CombatEngine:
	return _engine([_idle()], [K.card(0, [K.moon(gain)], R.SELF, "Gen"), spender, _filler(2), _filler(3)])


#region No passive bonus
func test_moonlight_adds_nothing_to_damage_or_block() -> void:
	var e: CombatEngine = _engine([_idle(), _idle()], [K.card(0, [K.dmg(3), K.blk(2)], R.OPPONENT_ALL)])
	e.gain_moonlight(9)
	e.play_card(0)
	assert_eq(_enemy_hits(e.event_log), [3, 3] as Array[int], "a pool of 9 changes no hit")
	assert_eq(_of_type(e.event_log, CombatEvent.Type.BLOCK_GAINED)[0].amount, 2, "nor the block")
	assert_eq(e.moonlight(), 9, "and nothing was spent")


func test_frail_cuts_plain_block_and_the_text_has_no_moonlight_part() -> void:
	var e: CombatEngine = _engine([_idle()], [K.card(0, [K.blk(4)], R.SELF)])
	e.witch.add_status(K.frail_status(), 2)
	e.gain_moonlight(3)
	var card: CardData = e.hand[0]
	var info: Dictionary = e.live_info(card)
	e.play_card(0)
	var cut: int = floori(4 * (1.0 - 0.1 * 2) + 1e-6)
	assert_eq(_of_type(e.event_log, CombatEvent.Type.BLOCK_GAINED)[0].amount, cut)
	assert_eq(card.get_live_rules_text(info), "Gain %d block" % cut)
	assert_false(card.get_live_formula(info).contains("Moonlight"))
#endregion


#region Moonlight pool
## Moonlight resets only through the end-of-turn status expiry: not on a break, not on a sacrifice.
func test_moonlight_resets_only_at_end_of_turn() -> void:
	var e: CombatEngine = _engine([_idle()], [_filler(1), _filler(1), _filler(0)])
	e.gain_moonlight(2)
	e.play_card(0)
	e.play_card(0)
	assert_eq(K.count_events(e, CombatEvent.Type.SEQUENCE_BROKEN), 1)
	assert_eq(e.moonlight(), 2, "a break keeps it")
	assert_true(e.sacrifice_card(0))
	assert_eq(e.moonlight(), 2, "a sacrifice keeps it")
	e.take_events()
	e.end_turn()
	assert_eq(e.moonlight(), 0)
	var expired: Array[CombatEvent] = _of_type(e.take_events(), CombatEvent.Type.STATUS_EXPIRED)
	assert_true(expired.any(func(ev: CombatEvent) -> bool: return ev.status is MoonlightStatus), "it expired with the turn")


## The optional cap clamps gains (0 = off, the default); spending fails without an event when short.
func test_cap_and_spending() -> void:
	var s: CombatSettings = _ladder()
	s.moonlight_cap = 3
	var e: CombatEngine = _engine([_idle()], [], s)
	e.gain_moonlight(2)
	e.gain_moonlight(5)
	assert_eq(e.moonlight(), s.moonlight_cap)
	var before: int = e.event_log.size()
	assert_false(e.spend_moonlight(s.moonlight_cap + 1))
	assert_eq(e.event_log.size(), before, "a failed spend records nothing")
	assert_true(e.spend_moonlight(s.moonlight_cap))
	assert_eq(e.event_log[e.event_log.size() - 1].type, CombatEvent.Type.STATUS_EXPIRED)
	assert_null(e.witch.find_status_of(MoonlightStatus))
	var off: CombatEngine = _engine([_idle()], [])
	off.gain_moonlight(500)
	assert_eq(off.moonlight(), 500, "no cap by default")
#endregion


#region The spend gate
## ACTIVATE: nothing happens unless the gate paid; it pays on EVERY resolution it can afford, replays included.
func test_gate_pays_on_every_affordable_replay() -> void:
	var gain: int = 2
	var cost: int = 2
	var spender: CardData = K.card(1, [K.spend(cost), K.paid(K.dmg(5))])
	var e: CombatEngine = _feed(gain, spender)
	e.play_card(0)
	assert_eq(e.moonlight(), gain)
	e.play_card(0)
	assert_eq(_enemy_hits(e.event_log), [5] as Array[int], "paid on its first resolution (Gen's replay refilled the pool)")
	assert_eq(e.moonlight(), gain + gain - cost)
	e.take_events()
	e.play_card(0)
	assert_eq(_enemy_hits(e.take_events()), [5] as Array[int], "and again on the replay")
	assert_eq(e.moonlight(), gain + gain - cost, "refilled and paid again")
	assert_eq(e.sequence.entries[1].times_paid, 2)


func test_short_gate_fizzles_and_only_an_activate_card_shows_it() -> void:
	var cost: int = 3
	var spender: CardData = K.card(1, [K.spend(cost), K.paid(K.dmg(5))])
	var e: CombatEngine = _feed(1, spender)
	e.play_card(0)
	e.play_card(0)
	assert_eq(_enemy_hits(e.event_log), [] as Array[int], "pool 2 of 3: nothing happens")
	assert_eq(K.count_events(e, CombatEvent.Type.EFFECT_FAILED), 1, "the fizzle is recorded")
	assert_eq(e.moonlight(), 2, "nothing spent")
	assert_eq(e.sequence.entries[1].times_paid, 0)
	# An EMPOWER card (a base effect too) fizzles quietly: its base part just plays.
	var empower: CardData = K.card(1, [K.spend(cost), K.empower(K.dmg(2), 4)])
	e = _feed(1, empower)
	e.play_card(0)
	e.play_card(0)
	assert_eq(_enemy_hits(e.event_log), [2] as Array[int], "the base part still plays")
	assert_eq(K.count_events(e, CombatEvent.Type.EFFECT_FAILED), 0)


func test_a_short_gate_reports_the_fizzle_once_not_on_every_replay() -> void:
	var spender: CardData = K.card(1, [K.spend(99), K.paid(K.dmg(5))])
	var e: CombatEngine = _feed(1, spender)
	e.play_card(0)
	e.play_card(0)
	e.play_card(0)
	e.play_card(0)
	assert_eq(_enemy_hits(e.event_log), [] as Array[int], "never payable")
	assert_eq(K.count_events(e, CombatEvent.Type.EFFECT_FAILED), 1, "only the card's first resolution shows the fizzle")


func test_empower_adds_the_bonus_to_the_same_hit_and_the_same_block() -> void:
	var cost: int = 2
	var base: int = 4
	var bonus: int = 5
	var punch: CardData = K.card(1, [K.spend(cost), K.empower(K.dmg(base), bonus)])
	var e: CombatEngine = _engine([_idle()], [punch])
	e.play_card(0)
	assert_eq(_enemy_hits(e.event_log), [base] as Array[int], "unpaid: the base applies")
	e = _engine([_idle()], [punch])
	e.gain_moonlight(cost)
	e.play_card(0)
	assert_eq(_enemy_hits(e.event_log), [base + bonus] as Array[int], "paid: ONE hit of base + bonus")
	assert_eq(e.moonlight(), 0)
	# Block: one gain, then Frail cuts the sum.
	var guard: CardData = K.card(1, [K.spend(cost), K.empower(K.blk(3), bonus)], R.SELF)
	e = _engine([_idle()], [guard])
	e.witch.add_status(K.frail_status(), 2)
	e.gain_moonlight(cost)
	e.play_card(0)
	var gains: Array[CombatEvent] = _of_type(e.event_log, CombatEvent.Type.BLOCK_GAINED)
	assert_eq(gains.size(), 1, "one block gain")
	assert_eq(gains[0].amount, floori((3 + bonus) * 0.8 + 1e-6), "Frail floors the sum")


func test_a_paid_bonus_hit_on_a_one_charge_shield_still_spends_one_charge() -> void:
	var cost: int = 2
	var punch: CardData = K.card(1, [K.spend(cost), K.empower(K.dmg(4), 4)])
	var e: CombatEngine = _engine([K.shielded_enemy(100, 1)], [punch])
	e.gain_moonlight(cost)
	e.play_card(0)
	assert_eq(e.enemies[0].health, 100, "the shield took the one hit")
	assert_eq(e.enemies[0].shield_charges, 0)


func test_if_paid_effects_follow_their_gate_only() -> void:
	var cost: int = 2
	var drawn: int = 2
	var sheep: CardData = K.card(1, [K.spend(cost), K.paid(K.draw(drawn))], R.SELF)
	var pile: Array[CardData] = [_filler(0), _filler(0), _filler(0), _filler(0)]
	var e: CombatEngine = _engine([_idle()], [sheep], null, pile)
	e.play_card(0)
	assert_eq(e.hand.size(), 0, "unpaid: no draw")
	e = _engine([_idle()], [sheep], null, pile)
	e.gain_moonlight(cost)
	e.play_card(0)
	assert_eq(e.hand.size(), drawn, "paid: draws")


func test_spend_all_drains_the_pool_and_scales_by_what_was_spent() -> void:
	var per: int = 2
	var pool: int = 5
	var moonfall: CardData = K.card(2, [K.spend(0, true), K.paid(K.mult_dmg(per, C.SPENT))], R.OPPONENT_ALL)
	var e: CombatEngine = _engine([_idle(), _idle()], [moonfall])
	e.gain_moonlight(pool)
	e.play_card(0)
	assert_eq(_enemy_hits(e.event_log), [per * pool, per * pool] as Array[int], "per Moonlight spent, every enemy")
	assert_eq(e.moonlight(), 0, "the whole pool is gone")
	# An empty pool fizzles: no 0-damage hit pops a shield charge.
	e = _engine([K.shielded_enemy(100, 1)], [K.card(2, [K.spend(0, true), K.paid(K.mult_dmg(per, C.SPENT))])])
	e.play_card(0)
	assert_eq(e.enemies[0].shield_charges, 1, "no payment, no hit")
	assert_eq(K.count_events(e, CombatEvent.Type.EFFECT_FAILED), 1)


func test_spend_all_then_draw_per_spent() -> void:
	var per: int = 2
	var pool: int = 5
	var weaver: CardData = K.card(2, [K.spend(0, true), K.paid(K.draw_per_moon(per))], R.SELF)
	var pile: Array[CardData] = [_filler(0), _filler(0), _filler(0), _filler(0), _filler(0), _filler(0)]
	var e: CombatEngine = _engine([_idle()], [weaver], null, pile)
	e.gain_moonlight(pool)
	e.play_card(0)
	assert_eq(e.hand.size(), floori(pool / float(per)))
	assert_eq(e.moonlight(), 0)


## Two gates on one card (a cauldron merge): each pays on its own, a paid flag never leaks into the second gate's effects.
func test_two_gates_keep_their_payments_apart() -> void:
	var first_cost: int = 1
	var merged: CardData = K.card(1, [K.spend(first_cost), K.empower(K.dmg(1), 2), K.spend(5), K.empower(K.blk(1), 3)])
	var e: CombatEngine = _engine([_idle()], [merged])
	e.gain_moonlight(2)
	e.play_card(0)
	assert_eq(_enemy_hits(e.event_log), [1 + 2] as Array[int], "the first gate paid")
	assert_eq(_of_type(e.event_log, CombatEvent.Type.BLOCK_GAINED)[0].amount, 1, "the second could not: its bonus did not apply")
	assert_eq(e.moonlight(), 2 - first_cost)


## Echo resolves an earlier card again with a fresh payment state.
func test_an_echo_pays_again_on_its_own() -> void:
	var cost: int = 1
	var pool: int = 10
	var spender: CardData = K.card(0, [K.spend(cost), K.paid(K.dmg(5))])
	var echo: CardData = K.card(1, [K.echo(1)], R.SELF)
	var e: CombatEngine = _engine([_idle()], [spender, echo])
	e.gain_moonlight(pool)
	e.play_card(0)
	e.take_events()
	e.play_card(0)
	# The replay of the spender, then the echo resolves it once more: two more payments.
	assert_eq(_enemy_hits(e.take_events()), [5, 5] as Array[int])
	assert_eq(e.moonlight(), pool - cost * 3)


func test_would_pay_and_would_spend_read_the_pool() -> void:
	var gate: SpendMoonlightEffect = K.spend(3)
	assert_false(gate.would_pay({"moonlight": 2}))
	assert_true(gate.would_pay({"moonlight": 3}))
	assert_eq(gate.would_spend({"moonlight": 5}), 3)
	assert_eq(gate.would_spend({"moonlight": 1}), 0)
	var all_gate: SpendMoonlightEffect = K.spend(0, true)
	assert_false(all_gate.would_pay({"moonlight": 0}))
	assert_eq(all_gate.would_spend({"moonlight": 4}), 4)
#endregion


#region Counters, caps and the other effects
func test_kiss_doubles_per_payment_up_to_its_cap() -> void:
	var amount: int = 3
	var kiss_hit: DamageEffect = K.dmg(amount)
	kiss_hit.if_paid = true
	kiss_hit.doubles_per_payment = true
	kiss_hit.max_doublings = 1
	var kiss: CardData = K.card(1, [K.spend(2), kiss_hit], R.OPPONENT_FRONT, "Kiss")
	var e: CombatEngine = _feed(2, kiss)
	for i: int in 4:
		e.play_card(0)
	assert_eq(_enemy_hits(e.event_log), [amount, amount * 2, amount * 2] as Array[int], "x2 once, never more")


func test_an_unpaid_resolution_does_not_count_toward_the_doubling() -> void:
	var amount: int = 3
	var kiss_hit: DamageEffect = K.dmg(amount)
	kiss_hit.if_paid = true
	kiss_hit.doubles_per_payment = true
	var kiss: CardData = K.card(1, [K.spend(2), kiss_hit])
	var e: CombatEngine = _engine([_idle()], [kiss, _filler(2)])
	e.play_card(0)
	assert_eq(e.sequence.entries[0].times_paid, 0, "short: it did not pay")
	e.gain_moonlight(2)
	e.play_card(0)
	assert_eq(_enemy_hits(e.event_log), [amount] as Array[int], "its first payment is not doubled")


func test_hand_other_counter_is_a_snapshot_with_a_cap() -> void:
	var cap: int = 3
	var others: int = 5
	var pool: GainMoonlightEffect = K.moon(0, C.HAND_OTHER, 1)
	pool.max_amount = cap
	var moon_pool: CardData = K.card(0, [pool], R.SELF, "Pool")
	var hand: Array[CardData] = [moon_pool]
	for i: int in others:
		hand.append(_filler(1))
	var e: CombatEngine = _engine([_idle()], hand)
	assert_eq(e.live_info(moon_pool).hand_others, others, "the live count excludes the card itself")
	e.play_card(0)
	assert_eq(e.moonlight(), mini(others, cap), "capped")
	e.play_card(0)
	assert_eq(e.moonlight(), 2 * mini(others, cap), "the replay agrees with the first resolution (a snapshot)")
	var small: CardData = K.card(0, [K.moon(0, C.HAND_OTHER, 1)], R.SELF, "Small")
	e = _engine([_idle()], [small, _filler(1)])
	e.play_card(0)
	assert_eq(e.moonlight(), 1, "1 other card")


func test_rem_hits_are_capped() -> void:
	var cap: int = 3
	var rem_hit: DamageEffect = K.multi_hit(4, C.SEQUENCE_POSITION)
	rem_hit.max_extra_hits = cap
	var rem: CardData = K.card(5, [rem_hit])
	var e: CombatEngine = _engine([_idle()], [_filler(1), _filler(2), _filler(3), _filler(4), rem])
	for i: int in 4:
		e.play_card(0)
	e.take_events()
	e.play_card(0)
	var hits: Array[int] = _enemy_hits(e.take_events())
	assert_eq(hits.size(), 1 + cap, "1 + min(position 5, cap) hits")
	assert_eq(hits[0], 4)


func test_gain_moonlight_paid_bonus_and_max() -> void:
	var base: int = 1
	var bonus: int = 3
	var gain: GainMoonlightEffect = K.moon(base)
	gain.paid_bonus = bonus
	var channel: CardData = K.card(1, [K.spend(2), gain], R.SELF)
	var e: CombatEngine = _engine([_idle()], [channel])
	e.play_card(0)
	assert_eq(e.moonlight(), base, "unpaid: the base")
	e = _engine([_idle()], [channel])
	e.gain_moonlight(2)
	e.play_card(0)
	assert_eq(e.moonlight(), base + bonus, "paid 2, gained base + bonus")
	var max_amount: int = 2
	var capped: GainMoonlightEffect = K.moon(0, C.SEQUENCE_CARD, 1)
	capped.max_amount = max_amount
	e = _engine([_idle()], [K.card(0, [capped], R.SELF), _filler(1), _filler(2), _filler(3)])
	for i: int in 4:
		e.play_card(0)
	# Resolutions count 1, 2, 3 and 4 cards in the sequence, each capped.
	assert_eq(e.moonlight(), 1 + 2 + 2 + 2)


func test_shield_cap_and_paid_bonus() -> void:
	var cap: int = 3
	var shield: GainShieldEffect = K.shield_fx(1)
	shield.cap = cap
	shield.paid_bonus = 1
	var cuddle: CardData = K.card(1, [K.spend(2), shield], R.SELF)
	var e: CombatEngine = _engine([_idle()], [cuddle])
	e.play_card(0)
	assert_eq(e.witch.shield_charges, 1)
	e = _engine([_idle()], [cuddle])
	e.gain_moonlight(2)
	e.play_card(0)
	assert_eq(e.witch.shield_charges, 2, "paid: 1 + 1")
	e = _engine([_idle()], [cuddle])
	e.witch.shield_charges = cap
	e.gain_moonlight(2)
	e.play_card(0)
	assert_eq(e.witch.shield_charges, cap, "at the cap: no more")


func test_strip_shield_removes_charges_before_the_hit() -> void:
	var charges: int = 2
	var needle: CardData = K.card(1, [K.spend(2), K.paid(K.strip(charges)), K.dmg(3)])
	var e: CombatEngine = _engine([K.shielded_enemy(50, charges)], [needle])
	e.gain_moonlight(2)
	e.play_card(0)
	assert_eq(e.enemies[0].shield_charges, 0)
	assert_eq(e.enemies[0].health, 50 - 3, "the hit landed")
	e = _engine([K.shielded_enemy(50, charges)], [needle])
	e.play_card(0)
	assert_eq(e.enemies[0].shield_charges, charges - 1, "unpaid: the hit just popped one charge")
	assert_eq(e.enemies[0].health, 50)
	assert_false(K.strip(1).deals_damage())
	assert_true(K.strip(1).uses_target())


func test_strip_shield_hits_every_enemy_of_a_sweep() -> void:
	var sweep: CardData = K.card(1, [K.strip(1)], R.OPPONENT_ALL)
	var e: CombatEngine = _engine([K.shielded_enemy(50, 2), K.shielded_enemy(50, 1)], [sweep])
	e.play_card(0)
	assert_eq([e.enemies[0].shield_charges, e.enemies[1].shield_charges], [1, 0])


func test_cleanse_removes_every_debuff_but_not_moonlight() -> void:
	var odd := StatusEffect.new()
	odd.id = &"odd"
	odd.display_name = "Odd"
	odd.debuff = true
	var buff := DamageUpStatus.new()
	buff.id = &"buff"
	buff.display_name = "Buff"
	var tea: CardData = K.card(1, [K.spend(2), K.paid(K.cleanse_fx())], R.SELF)
	var e: CombatEngine = _engine([_idle()], [tea])
	e.witch.add_status(K.weak_status(), 1)
	e.witch.add_status(K.frail_status(), 1)
	e.witch.add_status(K.poison_status(), 2)
	e.witch.add_status(odd, 1)
	e.witch.add_status(buff, 1)
	e.gain_moonlight(3)
	e.play_card(0)
	var left: PackedStringArray = []
	for status: StatusEffect in e.witch.statuses:
		left.append(String(status.id))
	left.sort()
	assert_eq(left, PackedStringArray(["buff", "moonlight"]), "debuffs gone, the buff and Moonlight stay")
	assert_eq(_of_type(e.event_log, CombatEvent.Type.STATUS_EXPIRED).size(), 4)
	assert_eq(e.moonlight(), 1)


## Eclipse: a Spend 5 gate then the halving, both on data; under the price it fizzles and spends nothing.
func test_halve_health_behind_the_gate() -> void:
	var price: int = 5
	var eclipse: CardData = K.card(0, [K.spend(price), K.paid(K.halve())])
	var e: CombatEngine = _engine([_idle(41)], [eclipse])
	e.enemies[0].block = 10
	e.gain_moonlight(price - 1)
	e.play_card(0)
	assert_eq(K.count_events(e, CombatEvent.Type.EFFECT_FAILED), 1)
	assert_eq(e.moonlight(), price - 1, "nothing spent")
	assert_eq(e.enemies[0].health, 41)
	e = _engine([_idle(41), _idle(41)], [eclipse])
	e.enemies[1].block = 10
	e.gain_moonlight(price + 1)
	e.play_card(0, e.enemies[1])
	assert_eq(e.moonlight(), 1)
	assert_eq(e.enemies[1].health, 21, "keeps the ceiling of 41 / 2")
	assert_eq(e.enemies[1].block, 10, "block ignored")
	assert_eq(e.enemies[0].health, 41)
	var boss: EnemyData = K.enemy(40, [K.action([K.dmg(1)])], "Boss")
	boss.phase_two_at = 0.5
	boss.phase_two_actions = [K.action([K.dmg(2)], R.OPPONENT_FRONT, "Rage")] as Array[EnemyActionData]
	e = _engine([boss], [eclipse])
	e.gain_moonlight(price)
	e.play_card(0)
	assert_eq(e.enemies[0].health, 20)
	assert_eq(K.count_events(e, CombatEvent.Type.PHASE_CHANGED), 1, "phase two triggers")


func test_a_clone_keeps_the_payments_so_a_preview_matches_the_real_play() -> void:
	var amount: int = 3
	var kiss_hit: DamageEffect = K.dmg(amount)
	kiss_hit.if_paid = true
	kiss_hit.doubles_per_payment = true
	var kiss: CardData = K.card(1, [K.spend(2), kiss_hit], R.OPPONENT_FRONT, "Kiss")
	var e: CombatEngine = _feed(2, kiss)
	e.play_card(0)
	e.play_card(0)
	var sim: CombatEngine = e.clone()
	assert_eq(sim.sequence.entries[1].times_paid, e.sequence.entries[1].times_paid)
	var preview: PlayOutcomePreview = e.preview_play_outcome(0)
	e.play_card(0)
	assert_eq(preview.enemies[0].total_damage(), amount * 2, "the preview shows the doubled hit")
	assert_eq(e.enemies[0].missing_health(), amount + amount * 2)
#endregion


#region Texts
func test_texts_and_spend_clauses() -> void:
	var punch: CardData = K.card(1, [K.spend(2), K.empower(K.dmg(4), 4)])
	assert_eq(punch.get_rules_text(), "Deal 4 damage. Spend 2: +4 damage")
	var sheep: CardData = K.card(1, [K.spend(2), K.paid(K.draw(2))], R.SELF)
	assert_eq(sheep.get_rules_text(), "Spend 2: Draw 2 cards")
	var moonfall: CardData = K.card(2, [K.spend(0, true), K.paid(K.mult_dmg(2, C.SPENT))])
	moonfall.sweep = true
	assert_eq(moonfall.get_rules_text(), "Sweep. Spend all: Deal 2 damage to every enemy per Moonlight spent")
	var flurry: CardData = K.card(2, [K.dmg(3), K.dmg(3), K.spend(2), K.paid(K.dmg(3))])
	assert_eq(flurry.get_rules_text(), "Deal 3 damage twice. Spend 2: hit once more")
	var tea: CardData = K.card(1, [K.spend(2), K.paid(K.cleanse_fx()), K.empower(K.blk(4), 3)], R.SELF)
	assert_eq(tea.get_rules_text(), "Gain 4 block. Spend 2: +3 block, remove your debuffs")
	assert_eq(K.strip(2).describe(), "Remove 2 shield charges")
	assert_eq(K.cleanse_fx().describe(), "Remove your debuffs")
	assert_eq(K.draw_per_moon(2).describe(), "Draw 1 card per 2 Moonlight spent")
	assert_eq(K.moon(1).describe(), "Gain 1 Moonlight")
	assert_eq(K.moon(0, C.SEQUENCE_CARD, 1).describe(), "Gain 1 Moonlight per card in the sequence")
	assert_eq(K.moon(0, C.HAND_OTHER, 1).describe(), "Gain 1 Moonlight per other card in your hand")
	assert_false(K.moon(1).uses_target())


func test_the_spend_clause_is_lit_when_the_pool_can_pay_it() -> void:
	var punch: CardData = K.card(1, [K.spend(2), K.empower(K.dmg(4), 4)])
	var short: Array[Dictionary] = punch.rules_parts({"moonlight": 1}, true)
	var enough: Array[Dictionary] = punch.rules_parts({"moonlight": 2}, true)
	assert_true(short[short.size() - 1].clause)
	assert_false(short[short.size() - 1].lit)
	assert_true(enough[enough.size() - 1].lit)
	assert_false(enough[0].clause, "the base sentence is plain")
	assert_true(punch.can_pay_spend({"moonlight": 2}))
	assert_false(punch.can_pay_spend({"moonlight": 1}))
	assert_true(punch.has_spend_gate())
	assert_false(_filler(1).has_spend_gate())


func test_live_spent_scales_the_clause_damage() -> void:
	var moonfall: CardData = K.card(2, [K.spend(0, true), K.paid(K.mult_dmg(2, C.SPENT))])
	moonfall.sweep = true
	assert_eq(moonfall.get_live_rules_text({"moonlight": 5, "living_enemies": 2, "position": 1}), "Sweep. Spend all: Deal 10 damage to every enemy")
	assert_eq(moonfall.get_live_rules_text({"moonlight": 0, "living_enemies": 2, "position": 1}), "Sweep. Spend all: Deal 2 damage to every enemy per Moonlight spent", "grey: the static clause")
#endregion
