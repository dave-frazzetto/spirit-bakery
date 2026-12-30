extends GutTest
## The Moonlight reserve meter (PRD new-moonlight-meter, ADR moonlight-is-a-reserve-meter-with-locked-room-reset-on-every-break,
## its break rule amended by ADR moonlight-break-frees-the-locked-room-and-keeps-the-free-moonlight):
## it fills by [member CombatSettings.moonlight_per_resolution] after every resolution of a player card, up to the room
## left (the cap minus free and locked); a spend gate pays once, when its card is played, from FREE Moonlight and its
## cost stays LOCKED while the card is in the sequence; the entry stays lit (paid effects on every replay, never paid
## again) or unlit (never retries); a break frees the locked room and keeps the free Moonlight, the end of the turn
## empties the meter. In-memory cards from combat_test_kit.gd; every expected
## number is derived from the fixture values and the settings in the test.

const K = preload("res://tests/support/combat_test_kit.gd")
const R = Targeting.Rule
const C = CardEffect.Counter


func _ladder() -> CombatSettings:
	var s := CombatSettings.new()
	s.allow_same_cost = false
	s.allow_same_kind = false
	s.allow_descending = false
	s.moonlight_cap = 99
	return s


## Settings with the meter's own gain switched off: for tests of a gate's effects with the meter set by hand.
func _flat() -> CombatSettings:
	var s: CombatSettings = _ladder()
	s.moonlight_per_resolution = 0
	return s


func _engine(foes: Array[EnemyData], hand: Array[CardData], settings: CombatSettings = null, draw_pile: Array[CardData] = []) -> CombatEngine:
	var e: CombatEngine = K.engine(foes, hand, draw_pile, [], settings if settings != null else _ladder())
	e.mana = 99
	return e


func _idle(hp: int = 1000) -> EnemyData:
	return K.enemy(hp)


func _filler(cost: int) -> CardData:
	return K.card(cost, [], R.SELF, "Filler%d" % cost)


func _chain(length: int) -> Array[CardData]:
	var out: Array[CardData] = []
	for i: int in length:
		out.append(_filler(i))
	return out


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


func _moonlight_events(events: Array[CombatEvent], type: CombatEvent.Type) -> Array[CombatEvent]:
	return _of_type(events, type).filter(func(ev: CombatEvent) -> bool: return ev.status is MoonlightStatus)


## Resolutions of a chain of [param n] cards over the turn: 1 + 2 + ... + n.
func _triangle(n: int) -> int:
	return n * (n + 1) / 2


#region The meter fills
func test_a_chain_fills_by_every_resolution_and_loose_cards_by_one_each() -> void:
	var s: CombatSettings = _ladder()
	var per: int = s.moonlight_per_resolution
	var length: int = 4
	var e: CombatEngine = _engine([_idle()], _chain(length), s)
	var climb: Array[int] = []
	for i: int in length:
		e.play_card(0)
		climb.append(e.moonlight())
	assert_eq(climb, [per * _triangle(1), per * _triangle(2), per * _triangle(3), per * _triangle(4)] as Array[int],
			"a chain of 4: 1, 3, 6, 10")
	# Every +1 is the normal Moonlight status event, after the effects of its resolution: the counter climbs card by card.
	var gains: Array[CombatEvent] = _moonlight_events(e.event_log, CombatEvent.Type.STATUS_APPLIED)
	assert_eq(gains.size(), _triangle(length), "one status event per resolution")
	assert_eq(gains[gains.size() - 1].amount, per * _triangle(length), "the last one carries the stacks now")
	# Loose cards (same cost: no link) each start a sequence of one; a break keeps the free Moonlight and the breaking
	# card adds its own resolution.
	var loose: Array[CardData] = [_filler(1), _filler(1), _filler(1), _filler(1)]
	e = _engine([_idle()], loose, s)
	for i: int in loose.size():
		e.play_card(0)
	assert_eq(K.count_events(e, CombatEvent.Type.SEQUENCE_BROKEN), loose.size() - 1)
	assert_eq(e.moonlight(), per * loose.size(), "4 loose cards: every break kept the meter, each card added its +1")


func test_the_cap_drops_the_excess_and_the_end_of_turn_empties_it() -> void:
	var s: CombatSettings = _ladder()
	s.moonlight_cap = 5
	var e: CombatEngine = _engine([_idle()], _chain(4), s)
	for i: int in 4:
		e.play_card(0)
	assert_eq(e.moonlight(), s.moonlight_cap, "10 resolutions, capped")
	assert_false(e.spend_moonlight(s.moonlight_cap + 1), "a failed spend")
	assert_eq(e.moonlight(), s.moonlight_cap, "takes nothing")
	e.hand.append(_filler(0))
	assert_true(e.sacrifice_card(0))
	assert_eq(e.moonlight(), s.moonlight_cap, "a sacrifice adds nothing")
	e.take_events()
	e.end_turn()
	assert_eq(e.moonlight(), 0, "the end of the turn empties it")
	var expired: Array[CombatEvent] = _moonlight_events(e.take_events(), CombatEvent.Type.STATUS_EXPIRED)
	assert_eq(expired.size(), 1)


func test_enemy_actions_add_nothing_and_a_won_fight_stops_the_gain() -> void:
	var e: CombatEngine = _engine([_idle(3)], [K.card(0, [K.dmg(3)])])
	e.play_card(0)
	assert_true(e.is_over())
	assert_eq(e.moonlight(), 0, "the killing resolution ended the fight: no gain after it")
	e = _engine([K.enemy(100, [K.action([K.dmg(1)])])], [_filler(0)])
	e.play_card(0)
	e.take_events()
	e.end_turn()
	assert_eq(_moonlight_events(e.take_events(), CombatEvent.Type.STATUS_APPLIED).size(), 0, "the enemy turn adds nothing")


func test_echoes_and_full_moon_replays_add_too() -> void:
	var s: CombatSettings = _ladder()
	var per: int = s.moonlight_per_resolution
	var full_moon: CardData = K.card(2, [ReplaySequenceEffect.new()], R.SELF, "Full Moon")
	var e: CombatEngine = _engine([_idle()], [_filler(0), _filler(1), full_moon], s)
	for i: int in 3:
		e.play_card(0)
	# Plays: 1, then 2, then 3 resolutions plus Full Moon's replay of the 2 cards before it.
	assert_eq(e.moonlight(), per * (_triangle(3) + 2))
	var echo: CardData = K.card(1, [K.echo(1)], R.SELF, "Echo")
	e = _engine([_idle()], [_filler(0), echo], s)
	e.play_card(0)
	e.play_card(0)
	# Filler, then Filler again + Echo + the echoed Filler.
	assert_eq(e.moonlight(), per * (1 + 3))
#endregion


#region Pay once
func test_a_spender_pays_before_its_own_gain() -> void:
	var s: CombatSettings = _ladder()
	var cost: int = 3
	var spender: CardData = K.card(0, [K.spend(cost), K.paid(K.dmg(5))])
	var e: CombatEngine = _engine([_idle()], [spender], s)
	e.gain_moonlight(cost - 1)
	e.play_card(0)
	assert_eq(_enemy_hits(e.event_log), [] as Array[int], "its own +1 comes after the gate: unlit")
	assert_eq(e.moonlight(), cost - 1 + s.moonlight_per_resolution, "nothing spent, then +1")
	assert_eq(K.count_events(e, CombatEvent.Type.EFFECT_FAILED), 1, "an ACTIVATE card shows the fizzle")
	e = _engine([_idle()], [spender], s)
	e.gain_moonlight(cost)
	e.play_card(0)
	assert_eq(_enemy_hits(e.event_log), [5] as Array[int], "lit")
	assert_eq(e.moonlight(), s.moonlight_per_resolution, "paid, then +1")
	var entry: SequenceEntry = e.sequence.entries[0]
	assert_true(entry.gate_evaluated and entry.gate_paid)


## ADR moonlight-spenders-pay-when-played: a spender pays from the meter as it is when played, before the replay of the
## cards before it fills it further (what the player sees on the meter is what decides).
func test_a_spender_pays_from_the_meter_shown_when_played() -> void:
	var s: CombatSettings = _ladder()
	var per: int = s.moonlight_per_resolution
	# After the first card the meter shows per; the replay of that card would add another per before the spender resolves.
	var short: CardData = K.card(1, [K.spend(per + 1), K.paid(K.dmg(5))])
	var e: CombatEngine = _engine([_idle()], [_filler(0), short], s)
	e.play_card(0)
	e.play_card(0)
	assert_false(e.sequence.entries[1].gate_paid, "short when played, even though the replay then filled the meter")
	assert_eq(_enemy_hits(e.event_log), [] as Array[int])
	var exact: CardData = K.card(1, [K.spend(per), K.paid(K.dmg(5))])
	e = _engine([_idle()], [_filler(0), exact], s)
	e.play_card(0)
	e.play_card(0)
	assert_true(e.sequence.entries[1].gate_paid, "the meter shown covers it")
	assert_eq(e.moonlight(), per * 2, "paid at play, then the replay and its own resolution add")


func test_a_lit_entry_fires_on_every_replay_without_paying_again() -> void:
	var s: CombatSettings = _ladder()
	var per: int = s.moonlight_per_resolution
	var cost: int = 2
	var spender: CardData = K.card(0, [K.spend(cost), K.paid(K.dmg(5))])
	var e: CombatEngine = _engine([_idle()], [spender, _filler(1), _filler(2)], s)
	e.gain_moonlight(cost)
	for i: int in 3:
		e.play_card(0)
	assert_eq(_enemy_hits(e.event_log), [5, 5, 5] as Array[int], "the paid hit on its play and both replays")
	assert_eq(e.moonlight(), per * _triangle(3), "paid once, at the start: the meter just climbed")
	assert_eq(_moonlight_events(e.event_log, CombatEvent.Type.STATUS_CHANGED).size(), 1, "one payment")


func test_an_unlit_entry_never_retries() -> void:
	var s: CombatSettings = _ladder()
	var cost: int = 2
	var spender: CardData = K.card(0, [K.spend(cost), K.paid(K.dmg(5))])
	var e: CombatEngine = _engine([_idle()], [spender, _filler(1), _filler(2), _filler(3)], s)
	for i: int in 4:
		e.play_card(0)
	assert_gt(e.moonlight(), cost, "the meter could pay it now")
	assert_eq(_enemy_hits(e.event_log), [] as Array[int], "but the entry stays unlit")
	assert_eq(K.count_events(e, CombatEvent.Type.EFFECT_FAILED), 1, "the fizzle shows once, on its first resolution")
	assert_false(e.sequence.entries[0].gate_paid)
	assert_eq(e.moonlight(), s.moonlight_per_resolution * _triangle(4), "and never spent anything")


## FR-6: no "worth paying" check. A paid Tempt on an enemy that is tempted already still pays.
func test_a_spender_pays_even_when_the_paid_effect_changes_nothing() -> void:
	var cost: int = 2
	var tempt: CardData = K.card(0, [K.spend(cost), K.paid(K.tempt_fx())])
	var e: CombatEngine = _engine([_idle()], [tempt], _flat())
	e.enemies[0].add_status(K.tempt_status(), 1)
	e.gain_moonlight(cost)
	e.play_card(0)
	assert_eq(e.moonlight(), 0, "paid")
	assert_true(e.sequence.entries[0].gate_paid)


func test_an_echo_of_a_lit_entry_fires_without_paying() -> void:
	var cost: int = 1
	var pool: int = 10
	var spender: CardData = K.card(0, [K.spend(cost), K.paid(K.dmg(5))])
	var echo: CardData = K.card(1, [K.echo(1)], R.SELF)
	var e: CombatEngine = _engine([_idle()], [spender, echo], _flat())
	e.gain_moonlight(pool)
	e.play_card(0)
	e.take_events()
	e.play_card(0)
	assert_eq(_enemy_hits(e.take_events()), [5, 5] as Array[int], "the replay and the echo")
	assert_eq(e.moonlight(), pool - cost, "paid once")


## FR-7, FR-8: a bonus scales with the cards in the sequence, read at every resolution, never with the meter.
func test_paid_effects_scale_with_the_cards_in_the_sequence() -> void:
	var per: int = 3
	var moonfall: CardData = K.card(0, [K.spend(1), K.paid(K.mult_dmg(per, C.SEQUENCE_CARD))], R.OPPONENT_ALL, "Fall")
	var e: CombatEngine = _engine([_idle(), _idle()], [moonfall, _filler(1)], _flat())
	e.gain_moonlight(10)
	e.play_card(0)
	assert_eq(_enemy_hits(e.event_log), [per, per] as Array[int], "1 card in the sequence, every enemy")
	e.take_events()
	e.play_card(0)
	assert_eq(_enemy_hits(e.take_events()), [per * 2, per * 2] as Array[int], "the replay counts 2 cards")
	# Unlit: no hit at all, so no 0-damage hit pops a shield charge.
	e = _engine([K.shielded_enemy(100, 1)], [K.card(2, [K.spend(1), K.paid(K.mult_dmg(per, C.SEQUENCE_CARD))])], _flat())
	e.play_card(0)
	assert_eq(e.enemies[0].shield_charges, 1, "no payment, no hit")


## Dreamweaver: draw per card in the sequence, at most [member DrawEffect.max_total].
func test_a_scaled_draw_is_capped() -> void:
	var cap: int = 2
	var weave := DrawEffect.new()
	weave.multiplier = C.SEQUENCE_CARD
	weave.max_total = cap
	var weaver: CardData = K.card(2, [K.spend(1), K.paid(weave)], R.SELF, "Weaver")
	var pile: Array[CardData] = []
	for i: int in 10:
		pile.append(_filler(9))
	var e: CombatEngine = _engine([_idle()], [_filler(0), _filler(1), weaver], _flat(), pile)
	e.gain_moonlight(1)
	e.play_card(0)
	e.play_card(0)
	var before: int = e.hand.size()
	e.play_card(0)
	# The play: Filler, Filler, then Weaver with 3 cards in the sequence, capped.
	assert_eq(e.hand.size() - (before - 1), cap, "3 cards in the sequence, capped at 2")
	assert_eq(weave.describe(), "Draw 1 card per card in the sequence (max %d)" % cap)


## Goodnight Kiss: while the entry is lit, the hit grows after each time the card resolves (replays and echoes), with no
## maximum; unlit it never grows, and a new play starts again from the base.
func test_kiss_grows_after_every_resolution_while_paid() -> void:
	var base: int = 4
	var growth: int = 3
	var kiss_hit: DamageEffect = K.dmg(base)
	kiss_hit.paid_growth = growth
	var kiss: CardData = K.card(0, [K.spend(1), kiss_hit], R.OPPONENT_FRONT, "Kiss")
	var hand: Array[CardData] = [kiss, _filler(1), _filler(2), _filler(3)]
	var e: CombatEngine = _engine([_idle()], hand, _flat())
	e.gain_moonlight(1)
	for i: int in 4:
		e.play_card(0)
	assert_eq(_enemy_hits(e.event_log), [base, base + growth, base + 2 * growth, base + 3 * growth] as Array[int], "it grows on every replay")
	e = _engine([_idle()], [kiss, K.card(1, [K.echo(1)], R.SELF)], _flat())
	e.gain_moonlight(1)
	for i: int in 2:
		e.play_card(0)
	assert_eq(_enemy_hits(e.event_log), [base, base + growth, base + 2 * growth] as Array[int], "the replay, then the echo")
	e = _engine([_idle()], hand, _flat())
	for i: int in 4:
		e.play_card(0)
	assert_eq(_enemy_hits(e.event_log), [base, base, base, base] as Array[int], "unlit: always the base")
	assert_eq(kiss.get_rules_text(), "Deal %d damage. Spend 1: +%d damage after each time this card resolves this turn" % [base, growth])


func test_kiss_starts_again_from_its_base_next_turn() -> void:
	var kiss_hit: DamageEffect = K.dmg(2)
	kiss_hit.paid_growth = 5
	var kiss: CardData = K.card(0, [K.spend(1), kiss_hit], R.OPPONENT_FRONT, "Kiss")
	var e: CombatEngine = _engine([_idle()], [kiss, _filler(1)], _flat())
	e.gain_moonlight(1)
	e.play_card(0)
	e.play_card(0)
	e.end_turn()
	e.gain_moonlight(1)
	var again: int = e.hand.find(kiss)
	assert_gt(again, -1, "the deck comes round again")
	e.play_card(again)
	assert_eq(_enemy_hits(e.event_log), [2, 7, 2] as Array[int])


## Counting Sheep's shape: a draw that always happens, one more when paid.
func test_paid_draw_adds_to_the_plain_draw() -> void:
	var draw: DrawEffect = K.empower(K.draw(1), 1) as DrawEffect
	var sheep: CardData = K.card(1, [K.spend(1), draw], R.SELF, "Sheep")
	for paid: bool in [false, true]:
		var pile: Array[CardData] = []
		for i: int in 10:
			pile.append(_filler(9))
		var e: CombatEngine = _engine([_idle()], [sheep], _flat(), pile)
		if paid:
			e.gain_moonlight(1)
		var before: int = e.hand.size()
		e.play_card(e.hand.find(sheep))
		assert_eq(e.hand.size() - (before - 1), 2 if paid else 1)
	assert_eq(sheep.get_rules_text(), "Draw 1 card. Spend 1: draw 1 more")
#endregion


#region Gate effects
func test_empower_adds_the_bonus_to_the_same_hit_and_the_same_block() -> void:
	var cost: int = 2
	var base: int = 4
	var bonus: int = 5
	var punch: CardData = K.card(1, [K.spend(cost), K.empower(K.dmg(base), bonus)])
	var e: CombatEngine = _engine([_idle()], [punch], _flat())
	e.play_card(0)
	assert_eq(_enemy_hits(e.event_log), [base] as Array[int], "unlit: the base applies")
	assert_eq(K.count_events(e, CombatEvent.Type.EFFECT_FAILED), 0, "an EMPOWER card fizzles quietly")
	e = _engine([_idle()], [punch], _flat())
	e.gain_moonlight(cost)
	e.play_card(0)
	assert_eq(_enemy_hits(e.event_log), [base + bonus] as Array[int], "lit: ONE hit of base + bonus")
	var guard: CardData = K.card(1, [K.spend(cost), K.empower(K.blk(3), bonus)], R.SELF)
	e = _engine([_idle()], [guard], _flat())
	e.witch.add_status(K.frail_status(), 2)
	e.gain_moonlight(cost)
	e.play_card(0)
	var gains: Array[CombatEvent] = _of_type(e.event_log, CombatEvent.Type.BLOCK_GAINED)
	assert_eq(gains.size(), 1, "one block gain")
	assert_eq(gains[0].amount, floori((3 + bonus) * 0.8 + 1e-6), "Frail floors the sum")


func test_moonlight_adds_nothing_to_damage_or_block() -> void:
	var e: CombatEngine = _engine([_idle(), _idle()], [K.card(0, [K.dmg(3), K.blk(2)], R.OPPONENT_ALL)], _flat())
	e.gain_moonlight(9)
	e.play_card(0)
	assert_eq(_enemy_hits(e.event_log), [3, 3] as Array[int], "a meter of 9 changes no hit")
	assert_eq(_of_type(e.event_log, CombatEvent.Type.BLOCK_GAINED)[0].amount, 2, "nor the block")


func test_shields_strip_cleanse_and_halve_behind_the_gate() -> void:
	var cap: int = 3
	var shield: GainShieldEffect = K.shield_fx(1)
	shield.cap = cap
	shield.paid_bonus = 1
	var cuddle: CardData = K.card(1, [K.spend(2), shield], R.SELF)
	var e: CombatEngine = _engine([_idle()], [cuddle], _flat())
	e.gain_moonlight(2)
	e.play_card(0)
	assert_eq(e.witch.shield_charges, 2, "lit: 1 + 1")
	var charges: int = 2
	var needle: CardData = K.card(1, [K.spend(2), K.paid(K.strip(charges)), K.dmg(3)])
	e = _engine([K.shielded_enemy(50, charges)], [needle], _flat())
	e.gain_moonlight(2)
	e.play_card(0)
	assert_eq(e.enemies[0].shield_charges, 0)
	assert_eq(e.enemies[0].health, 50 - 3, "the hit landed")
	var tea: CardData = K.card(1, [K.spend(2), K.paid(K.cleanse_fx())], R.SELF)
	e = _engine([_idle()], [tea], _flat())
	e.witch.add_status(K.frail_status(), 1)
	e.witch.add_status(K.poison_status(), 2)
	e.gain_moonlight(3)
	e.play_card(0)
	var left: PackedStringArray = []
	for status: StatusEffect in e.witch.statuses:
		left.append(String(status.id))
	assert_eq(left, PackedStringArray(["moonlight"]), "debuffs gone, Moonlight stays")
	var price: int = 5
	var eclipse: CardData = K.card(0, [K.spend(price), K.paid(K.halve())])
	e = _engine([_idle(41)], [eclipse], _flat())
	e.enemies[0].block = 10
	e.gain_moonlight(price)
	e.play_card(0)
	assert_eq(e.enemies[0].health, 21, "keeps the ceiling of 41 / 2, block ignored")


func test_hand_other_counter_is_a_snapshot() -> void:
	var per: int = 2
	var others: int = 5
	var moon_pool: CardData = K.card(0, [K.mult_dmg(per, C.HAND_OTHER)], R.OPPONENT_FRONT, "Pool")
	var hand: Array[CardData] = [moon_pool]
	for i: int in others:
		hand.append(_filler(1))
	var e: CombatEngine = _engine([_idle()], hand, _flat())
	assert_eq(e.live_info(moon_pool).hand_others, others, "the live count excludes the card itself")
	e.play_card(0)
	e.play_card(0)
	assert_eq(_enemy_hits(e.event_log), [per * others, per * others] as Array[int],
			"the replay agrees with the first resolution (a snapshot)")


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
#endregion


#region Clones and previews
func test_a_clone_keeps_the_paid_state_and_the_preview_matches_the_real_play() -> void:
	var s: CombatSettings = _ladder()
	var cost: int = 2
	var spender: CardData = K.card(0, [K.spend(cost), K.paid(K.dmg(5))], R.OPPONENT_FRONT, "Spender")
	var unlit: CardData = K.card(1, [K.spend(99), K.paid(K.dmg(7))], R.OPPONENT_FRONT, "Unlit")
	var e: CombatEngine = _engine([_idle()], [spender, unlit, _filler(2)], s)
	e.gain_moonlight(cost)
	e.play_card(0)
	e.play_card(0)
	assert_false(e.sequence.entries[1].gate_paid, "short when it was played")
	e.gain_moonlight(98)
	var sim: CombatEngine = e.clone()
	for i: int in e.sequence.entries.size():
		var real: SequenceEntry = e.sequence.entries[i]
		var copy: SequenceEntry = sim.sequence.entries[i]
		assert_eq([copy.gate_evaluated, copy.gate_paid], [real.gate_evaluated, real.gate_paid])
	var preview: PlayOutcomePreview = e.preview_play_outcome(0)
	sim.play_card(0)
	var before: int = e.enemies[0].health
	e.play_card(0)
	assert_eq(preview.enemies[0].total_damage(), before - e.enemies[0].health, "the preview agrees with the real play")
	assert_eq(before - e.enemies[0].health, 5, "the lit replay fires, the unlit one does not retry")
	assert_eq(sim.moonlight(), e.moonlight(), "and so does the meter")
#endregion


#region The reserve meter
func _reserve(cap: int = 10) -> CombatSettings:
	var s: CombatSettings = _ladder()
	s.moonlight_cap = cap
	return s


func test_a_payment_moves_its_cost_from_free_to_locked() -> void:
	var s: CombatSettings = _reserve()
	var per: int = s.moonlight_per_resolution
	var cost: int = 4
	var spender: CardData = K.card(0, [K.spend(cost), K.paid(K.dmg(5))])
	var e: CombatEngine = _engine([_idle()], [spender], s)
	var pool: int = cost + 2
	e.gain_moonlight(pool)
	e.take_events()
	e.play_card(0)
	assert_true(e.sequence.entries[0].gate_paid, "lit")
	assert_eq(e.moonlight_locked, cost, "the cost is locked")
	assert_eq(e.sequence.entries[0].locked, cost, "on the entry that paid it")
	assert_eq(e.moonlight(), pool - cost + per, "free: what was left, then its own +1")
	var locks: Array[CombatEvent] = _of_type(e.take_events(), CombatEvent.Type.MOONLIGHT_LOCKED)
	assert_eq(locks.size(), 1, "one lock event")
	assert_eq(locks[0].amount, cost, "it carries the locked total")
	assert_eq(e.moonlight_room(), s.moonlight_cap - e.moonlight() - cost)


func test_free_plus_locked_never_passes_the_cap_and_the_excess_is_lost() -> void:
	var s: CombatSettings = _reserve(6)
	var cost: int = 3
	var spender: CardData = K.card(0, [K.spend(cost), K.paid(K.dmg(1))])
	var hand: Array[CardData] = [spender]
	for i: int in range(1, 5):
		hand.append(_filler(i))
	var e: CombatEngine = _engine([_idle()], hand, s)
	e.gain_moonlight(cost)
	for i: int in hand.size():
		e.play_card(0)
		assert_lte(e.moonlight() + e.moonlight_locked, s.moonlight_cap, "free plus locked within the cap")
	assert_eq(e.moonlight_locked, cost, "the spender is still in the sequence")
	assert_eq(e.moonlight(), s.moonlight_cap - cost, "free fills only the room left")
	assert_gt(K.count_events(e, CombatEvent.Type.MOONLIGHT_WASTED), 0, "gains with no room were lost")


func test_locked_moonlight_never_pays_a_second_spender() -> void:
	var s: CombatSettings = _reserve()
	var first: CardData = K.card(0, [K.spend(4), K.paid(K.dmg(1))], R.OPPONENT_FRONT, "First")
	var second_cost: int = 5
	var second: CardData = K.card(1, [K.spend(second_cost), K.paid(K.dmg(7))], R.OPPONENT_FRONT, "Second")
	var e: CombatEngine = _engine([_idle()], [first, second], s)
	e.gain_moonlight(6)
	e.play_card(0)
	# Free is 2 + the first card's +1: short of the second's cost, though free plus locked would cover it.
	assert_lt(e.moonlight(), second_cost)
	assert_gte(e.moonlight() + e.moonlight_locked, second_cost)
	e.play_card(0)
	assert_false(e.sequence.entries[1].gate_paid, "only free Moonlight pays")
	assert_eq(e.moonlight_locked, 4, "nothing more locked")
	assert_false(_enemy_hits(e.event_log).has(7))


func test_a_break_frees_the_locked_room_and_keeps_the_free_moonlight() -> void:
	var s: CombatSettings = _reserve()
	var per: int = s.moonlight_per_resolution
	var spender: CardData = K.card(0, [K.spend(2), K.paid(K.dmg(1))], R.OPPONENT_FRONT, "Spender")
	var breaker: CardData = K.card(0, [K.spend(1), K.paid(K.dmg(9))], R.OPPONENT_FRONT, "Breaker")
	var e: CombatEngine = _engine([_idle()], [spender, _filler(1), breaker], s)
	e.gain_moonlight(5)
	e.play_card(0)
	e.play_card(0)
	var free_before: int = e.moonlight()
	assert_gt(free_before, 1)
	assert_gt(e.moonlight_locked, 0)
	e.take_events()
	e.play_card(0)
	var events: Array[CombatEvent] = e.take_events()
	assert_eq(_of_type(events, CombatEvent.Type.SEQUENCE_BROKEN).size(), 1, "cost 0 after cost 1 breaks")
	assert_true(e.sequence.entries[0].gate_paid, "a spender that breaks the sequence pays from the kept free Moonlight")
	assert_eq(e.moonlight_locked, 1, "the old locked room freed; only the breaker's payment is locked")
	assert_eq(e.moonlight(), free_before - 1 + per, "free kept, minus the breaker's payment, plus its own +1")
	assert_true(_enemy_hits(events).has(9), "the lit breaker's paid effect fired")
	# The break frees the locked room before the breaking card enters, and the free Moonlight never expires.
	var freed_at: int = -1
	var added_at: int = -1
	for i: int in events.size():
		var ev: CombatEvent = events[i]
		if ev.type == CombatEvent.Type.MOONLIGHT_LOCKED and ev.amount == 0 and freed_at < 0:
			freed_at = i
		if ev.type == CombatEvent.Type.ENTRY_ADDED and added_at < 0:
			added_at = i
	assert_true(freed_at >= 0 and freed_at < added_at, "MOONLIGHT_LOCKED 0 before ENTRY_ADDED")
	assert_true(_moonlight_events(events, CombatEvent.Type.STATUS_EXPIRED).is_empty(), "the free Moonlight stayed")


func test_a_breaking_spender_short_of_free_moonlight_stays_unlit() -> void:
	var s: CombatSettings = _reserve()
	var spender: CardData = K.card(0, [K.spend(3), K.paid(K.dmg(1))], R.OPPONENT_FRONT, "Spender")
	var breaker: CardData = K.card(0, [K.spend(s.moonlight_cap), K.paid(K.dmg(9))], R.OPPONENT_FRONT, "Breaker")
	var e: CombatEngine = _engine([_idle()], [spender, _filler(1), breaker], s)
	e.gain_moonlight(3)
	e.play_card(0)
	e.play_card(0)
	# Free plus the freed room would not matter: only free Moonlight pays, and it is short of the whole cap.
	assert_lt(e.moonlight(), s.moonlight_cap)
	e.play_card(0)
	assert_false(e.sequence.entries[0].gate_paid)
	assert_eq(e.moonlight_locked, 0)


func test_a_moon_phase_link_locks_its_payment_on_the_moon_phase_entry() -> void:
	var s: CombatSettings = _reserve()
	var pay: int = 3
	var phase: CardData = K.card(1, [], R.SELF, "Phase")
	phase.moon_phase = true
	phase.moon_phase_cost = pay
	var follower: CardData = _filler(5)
	var e: CombatEngine = _engine([_idle()], [phase, follower], s)
	e.gain_moonlight(pay)
	e.play_card(0)
	e.play_card(0)
	assert_eq(e.sequence.entries.size(), 2, "the paid link holds")
	assert_eq(e.sequence.entries[0].locked, pay, "locked on the Moon-phase entry")
	assert_eq(e.moonlight_locked, pay)


func test_the_end_of_turn_empties_free_and_locked() -> void:
	var s: CombatSettings = _reserve()
	var spender: CardData = K.card(0, [K.spend(2), K.paid(K.dmg(1))])
	var e: CombatEngine = _engine([K.enemy(100, [K.action([K.dmg(1)])])], [spender], s)
	e.gain_moonlight(4)
	e.play_card(0)
	assert_gt(e.moonlight_locked, 0)
	e.end_turn()
	assert_eq([e.moonlight(), e.moonlight_locked], [0, 0])


func test_a_clone_and_the_preview_follow_the_lock() -> void:
	var s: CombatSettings = _reserve()
	var cost: int = 3
	var spender: CardData = K.card(0, [K.spend(cost), K.paid(K.dmg(1))], R.OPPONENT_FRONT, "Spender")
	var big: CardData = K.card(1, [K.spend(s.moonlight_cap), K.paid(K.dmg(1))], R.OPPONENT_FRONT, "Big")
	var next: CardData = K.card(1, [K.spend(1), K.paid(K.dmg(1))], R.OPPONENT_FRONT, "Next")
	var loose: CardData = _filler(0)
	var e: CombatEngine = _engine([_idle()], [spender, big, next, loose], s)
	e.gain_moonlight(cost + 1)
	e.play_card(0)
	var sim: CombatEngine = e.clone()
	assert_eq(sim.moonlight_locked, e.moonlight_locked)
	assert_eq(sim.sequence.entries[0].locked, e.sequence.entries[0].locked)
	# "Next" (index 1 now) would pay 1: what it locks and what is left.
	var pay: PlayOutcomePreview = e.preview_play_outcome(1)
	assert_eq(pay.moonlight_locked_by_play, 1)
	assert_eq([pay.locked_before, pay.locked_after], [cost, cost + 1])
	assert_false(pay.breaks_sequence)
	assert_eq(pay.locked_freed, 0)
	# "Big" asks the whole cap: never payable with something locked.
	var short: PlayOutcomePreview = e.preview_play_outcome(0)
	assert_eq(short.moonlight_needed, s.moonlight_cap)
	assert_eq(short.moonlight_locked_by_play, 0)
	# A loose card would break: the locked room frees, the free Moonlight stays and the card adds its +1.
	var free_now: int = e.moonlight()
	var reset: PlayOutcomePreview = e.preview_play_outcome(2)
	assert_true(reset.breaks_sequence)
	assert_eq(reset.locked_freed, cost)
	assert_eq(reset.locked_after, 0)
	assert_eq(reset.moonlight_after, free_now + s.moonlight_per_resolution)
	e.play_card(2)
	assert_eq(e.moonlight(), reset.moonlight_after, "the preview agrees with the real play")
#endregion


#region Merged gates
func test_a_merged_card_has_one_summed_gate_first() -> void:
	var a: CardData = K.card(1, [K.dmg(2), K.spend(1), K.paid(K.dmg(4))], R.OPPONENT_FRONT, "A")
	var b: CardData = K.card(1, [K.spend(2), K.paid(K.blk(5))], R.SELF, "B")
	var merged: CardData = CardMerger.merge(a, b)
	var gates: Array[CardEffect] = merged.effects.filter(func(fx: CardEffect) -> bool: return fx is SpendMoonlightEffect)
	assert_eq(gates.size(), 1, "one gate")
	assert_true(merged.effects[0] is SpendMoonlightEffect, "first in its effects")
	assert_eq((merged.effects[0] as SpendMoonlightEffect).cost, 1 + 2)
	assert_eq(merged.get_rules_text(), "Deal 2 damage. Spend 3: Deal 4 damage, Gain 5 block")
	var e: CombatEngine = _engine([_idle()], [merged], _flat())
	e.gain_moonlight(2)
	e.play_card(0)
	assert_eq(_enemy_hits(e.event_log), [2] as Array[int], "unlit: neither half's paid effect")
	assert_eq(e.witch.block, 0)
	e = _engine([_idle()], [merged], _flat())
	e.gain_moonlight(3)
	e.play_card(0)
	assert_eq(_enemy_hits(e.event_log), [2, 4] as Array[int], "lit: both halves")
	assert_eq(e.witch.block, 5)
	var big: CardData = K.card(1, [K.spend(CardMerger.gate_cap())], R.SELF, "Big")
	var capped: CardData = CardMerger.merge(big, big)
	assert_eq((capped.effects[0] as SpendMoonlightEffect).cost, CardMerger.gate_cap(), "never above the cap")
	assert_false(CardMerger.merge(_filler(1), _filler(2)).has_spend_gate(), "no gate when neither source has one")
#endregion


#region Texts
func test_texts_and_spend_clauses() -> void:
	var punch: CardData = K.card(1, [K.spend(2), K.empower(K.dmg(4), 4)])
	assert_eq(punch.get_rules_text(), "Deal 4 damage. Spend 2: +4 damage")
	var sheep: CardData = K.card(1, [K.spend(2), K.paid(K.draw(2))], R.SELF)
	assert_eq(sheep.get_rules_text(), "Spend 2: Draw 2 cards")
	var moonfall: CardData = K.card(2, [K.spend(5), K.paid(K.mult_dmg(3, C.SEQUENCE_CARD))])
	moonfall.sweep = true
	assert_eq(moonfall.get_rules_text(), "Sweep. Spend 5: Deal 3 damage to every enemy per card in the sequence")
	# Lit in hand, the clause shows the damage of the play: played third, 3 x 3 cards.
	var lit: Array[Dictionary] = moonfall.rules_parts({"moonlight": 5, "position": 3}, true)
	assert_eq(lit[lit.size() - 1].text, "Spend 5: Deal 9 damage to every enemy")
	var flurry: CardData = K.card(2, [K.dmg(3), K.dmg(3), K.spend(2), K.paid(K.dmg(3))])
	assert_eq(flurry.get_rules_text(), "Deal 3 damage twice. Spend 2: hit once more")


func test_the_spend_clause_is_lit_when_the_meter_can_pay_it() -> void:
	var punch: CardData = K.card(1, [K.spend(2), K.empower(K.dmg(4), 4)])
	var short: Array[Dictionary] = punch.rules_parts({"moonlight": 1}, true)
	var enough: Array[Dictionary] = punch.rules_parts({"moonlight": 2}, true)
	assert_true(short[short.size() - 1].clause)
	assert_false(short[short.size() - 1].lit)
	assert_true(enough[enough.size() - 1].lit)
	assert_true(punch.can_pay_spend({"moonlight": 2}))
	assert_false(punch.can_pay_spend({"moonlight": 1}))
#endregion
