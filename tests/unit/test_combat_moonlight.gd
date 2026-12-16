extends GutTest
## Moonlight and the Dreams card effects (SDD 6 dreams card pool FR-9..FR-12, FR-14, FR-21..FR-23): in-memory cards
## from combat_test_kit.gd; every expected number is derived from the fixture values in the test.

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


## Worked example: Moonlight Beam (0: deal 1, gain 1) -> Pillow Punch (1: deal 4). Beam resolves twice (+2 Moonlight,
## read live: its replay hit already gets the first stack), Punch deals 4 + 2.
func test_worked_example_beam_then_punch() -> void:
	var beam: CardData = K.card(0, [K.dmg(1), K.moon(1)])
	var punch: CardData = K.card(1, [K.dmg(4)])
	var e: CombatEngine = _engine([_idle()], [beam, punch])
	e.play_card(0)
	assert_eq(e.moonlight(), 1)
	e.take_events()
	e.play_card(0)
	assert_eq(e.moonlight(), 2, "Beam resolved twice")
	assert_eq(_enemy_hits(e.take_events()), [1 + 1, 4 + 2] as Array[int], "Beam's replay gets 1, Punch gets 2")
	var applied: Array[CombatEvent] = _of_type(e.event_log, CombatEvent.Type.STATUS_APPLIED)
	assert_eq(applied[applied.size() - 1].amount, 2, "STATUS_APPLIED carries the stacks after")
	assert_eq(applied[applied.size() - 1].source, e.witch)
	assert_not_null(applied[applied.size() - 1].entry, "the event carries the entry gaining it")


## Moonlight adds +1 per stack to the block the witch gains (once per gain, read live, BEFORE Frail floors it); it never
## adds to self-damage; every Sweep target gets +M. Enemy block is unchanged.
func test_moonlight_boosts_witch_block_then_frail_floors_and_never_self_damage() -> void:
	var e: CombatEngine = _engine([_idle(), _idle(), _idle()], [K.card(0, [K.blk(2), K.dmg(2, R.SELF)], R.SELF)])
	e.gain_moonlight(3)
	e.play_card(0)
	assert_eq(_of_type(e.event_log, CombatEvent.Type.BLOCK_GAINED)[0].amount, 2 + 3, "block + Moonlight")
	var self_hit: CombatEvent = _of_type(e.event_log, CombatEvent.Type.DAMAGE)[0]
	assert_eq(self_hit.amount + self_hit.blocked, 2, "self-damage unchanged")
	# Frail applies after Moonlight: floor((base + M) x (1 - 10% x stacks)).
	var frail_stacks: int = 2
	e = _engine([_idle()], [K.card(0, [K.blk(4)], R.SELF)])
	e.witch.add_status(K.frail_status(), frail_stacks)
	e.gain_moonlight(3)
	e.play_card(0)
	var factor: float = 1.0 - 0.1 * frail_stacks
	assert_eq(_of_type(e.event_log, CombatEvent.Type.BLOCK_GAINED)[0].amount, floori((4 + 3) * factor + 1e-6), "Frail floors the sum")
	# The live text and formula read the same numbers.
	var card: CardData = K.card(0, [K.blk(4)], R.SELF)
	var info: Dictionary = e.live_info(card)
	assert_eq(card.get_live_rules_text(info), "Gain %d block" % floori((4 + 3) * factor + 1e-6))
	assert_false(card.get_live_formula(info).is_empty(), "Block now explains the sum")
	# An enemy's block never gets the witch's Moonlight.
	var ctx := EffectContext.new(e, e.enemies[0], R.SELF)
	ctx.gain_block(e.enemies[0], 5)
	assert_eq(e.enemies[0].block, 5, "enemy block unchanged")
	e = _engine([_idle(), _idle(), _idle()], [K.card(0, [K.dmg(3)], R.OPPONENT_ALL)])
	e.gain_moonlight(2)
	e.play_card(0)
	assert_eq(_enemy_hits(e.event_log), [5, 5, 5] as Array[int], "each Sweep target gets base + M")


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


## The optional cap clamps gains (0 = off); spending fails without an event when short, and the status goes at 0.
func test_cap_and_spending() -> void:
	var s: CombatSettings = _ladder()
	s.moonlight_cap = 3
	var e: CombatEngine = _engine([_idle()], [], s)
	e.gain_moonlight(2)
	e.gain_moonlight(5)
	assert_eq(e.moonlight(), s.moonlight_cap)
	var before: int = e.event_log.size()
	e.gain_moonlight(1)
	assert_eq(e.event_log.size(), before, "at the cap: nothing happens")
	assert_false(e.spend_moonlight(s.moonlight_cap + 1))
	assert_eq(e.event_log.size(), before, "a failed spend records nothing")
	assert_true(e.spend_moonlight(1))
	assert_eq(e.event_log[e.event_log.size() - 1].type, CombatEvent.Type.STATUS_CHANGED)
	assert_eq(e.event_log[e.event_log.size() - 1].amount, s.moonlight_cap - 1)
	assert_true(e.spend_moonlight(s.moonlight_cap - 1))
	assert_eq(e.event_log[e.event_log.size() - 1].type, CombatEvent.Type.STATUS_EXPIRED)
	assert_null(e.witch.find_status_of(MoonlightStatus))
	var off: CombatEngine = _engine([_idle()], [])
	off.gain_moonlight(500)
	assert_eq(off.moonlight(), 500, "no cap by default")


## Moonfall: (1 + M) x M to every enemy; 0 with no Moonlight.
func test_moonlight_multiplier() -> void:
	var moonfall: CardData = K.card(3, [K.mult_dmg(1, C.MOONLIGHT)], R.OPPONENT_ALL)
	var e: CombatEngine = _engine([_idle(), _idle()], [moonfall])
	e.gain_moonlight(4)
	e.play_card(0)
	assert_eq(_enemy_hits(e.event_log), [(1 + 4) * 4, (1 + 4) * 4] as Array[int])
	e = _engine([_idle(), _idle()], [moonfall])
	e.play_card(0)
	assert_eq(_enemy_hits(e.event_log), [0, 0] as Array[int], "no Moonlight: 0")


## Slumber Party: (8 + M) x living enemies as ONE hit on the aimed enemy, +1 mana on every resolution.
func test_living_enemy_multiplier_and_mana_every_resolution() -> void:
	var party: CardData = K.card(1, [K.mult_dmg(8, C.LIVING_ENEMY), K.mana(1)])
	var e: CombatEngine = _engine([_idle(), _idle(), _idle()], [party, _filler(2)])
	e.gain_moonlight(2)
	e.mana = 3
	e.play_card(0)
	assert_eq(_enemy_hits(e.event_log), [(8 + 2) * 3] as Array[int], "one hit")
	assert_eq(e.enemies[0].missing_health(), (8 + 2) * 3, "on the aimed enemy")
	assert_eq(e.enemies[1].missing_health(), 0)
	assert_eq(e.mana, 3 - 1 + 1)
	e.play_card(0)
	assert_eq(e.mana, 3 - 1 + 1 - 2 + 1, "the replay gains mana again")


## R.E.M.-style damage as the 3rd entry hits (position + 1) = 4 times, each for base + M.
func test_hits_per_sequence_position() -> void:
	var rem: CardData = K.card(3, [K.multi_hit(4, C.SEQUENCE_POSITION)])
	var e: CombatEngine = _engine([_idle()], [_filler(1), _filler(2), rem])
	e.gain_moonlight(1)
	e.play_card(0)
	e.play_card(0)
	e.take_events()
	e.play_card(0)
	assert_eq(_enemy_hits(e.take_events()), [5, 5, 5, 5] as Array[int])


## Goodnight Kiss: (b + M) x M where b doubles along its own resolutions in one sequence, restarting after a break.
func test_base_doubles_along_its_resolutions() -> void:
	var kiss: CardData = K.card(1, [K.mult_dmg(2, C.MOONLIGHT, true)], R.OPPONENT_FRONT, "Kiss")
	var kiss2: CardData = K.card(1, [K.mult_dmg(2, C.MOONLIGHT, true)], R.OPPONENT_FRONT, "Kiss2")
	var e: CombatEngine = _engine([_idle(10000)], [kiss, _filler(2), _filler(3), kiss2])
	e.gain_moonlight(3)
	for i: int in 4:
		e.play_card(0)
	assert_eq(K.count_events(e, CombatEvent.Type.SEQUENCE_BROKEN), 1)
	assert_eq(_enemy_hits(e.event_log), [(2 + 3) * 3, (4 + 3) * 3, (8 + 3) * 3, (2 + 3) * 3] as Array[int])


## Channel doubles on every replay; Deep Sleep counts every entry including itself on every resolution; Dreamweaver
## draws floor(M / per).
func test_moonlight_gainers_and_draw() -> void:
	var e: CombatEngine = _engine([_idle()], [K.card(1, [K.double_moon()], R.SELF), _filler(2)])
	e.gain_moonlight(1)
	e.play_card(0)
	assert_eq(e.moonlight(), 2)
	e.play_card(0)
	assert_eq(e.moonlight(), 4, "doubled again on the replay")
	var deep: CardData = K.card(2, [K.moon(0, C.SEQUENCE_CARD, 1)], R.SELF)
	e = _engine([_idle()], [_filler(0), _filler(1), deep, _filler(3)])
	e.play_card(0)
	e.play_card(0)
	e.play_card(0)
	assert_eq(e.moonlight(), 3, "3 entries, itself included")
	e.play_card(0)
	assert_eq(e.moonlight(), 3 + 4)
	var pile: Array[CardData] = [_filler(0), _filler(0), _filler(0), _filler(0), _filler(0), _filler(0)]
	e = _engine([_idle()], [K.card(0, [K.draw_per_moon(2)], R.SELF)], null, pile)
	e.gain_moonlight(5)
	e.play_card(0)
	assert_eq(e.hand.size(), floori(5 / 2.0))


## Eclipse: under the cost it fizzles (EFFECT_FAILED, nothing spent); otherwise it spends first and the aimed enemy
## loses the floor of half its health (keeps the ceiling), ignoring block, with no Moonlight bonus; phase two triggers.
func test_halve_health() -> void:
	var eclipse: CardData = K.card(0, [K.halve(3)])
	var e: CombatEngine = _engine([_idle(41)], [eclipse])
	e.enemies[0].block = 10
	e.gain_moonlight(2)
	e.play_card(0)
	assert_eq(K.count_events(e, CombatEvent.Type.EFFECT_FAILED), 1)
	assert_eq(e.moonlight(), 2, "nothing spent")
	assert_eq(e.enemies[0].health, 41)
	e = _engine([_idle(41), _idle(41)], [eclipse])
	e.enemies[1].block = 10
	e.gain_moonlight(4)
	e.play_card(0, e.enemies[1])
	assert_eq(e.moonlight(), 4 - 3)
	assert_eq(e.enemies[1].health, 21, "keeps the ceiling of 41 / 2")
	assert_eq(e.enemies[1].block, 10, "block ignored")
	assert_eq(e.enemies[0].health, 41)
	var boss: EnemyData = K.enemy(40, [K.action([K.dmg(1)])], "Boss")
	boss.phase_two_at = 0.5
	boss.phase_two_actions = [K.action([K.dmg(2)], R.OPPONENT_FRONT, "Rage")] as Array[EnemyActionData]
	e = _engine([boss], [eclipse])
	e.gain_moonlight(3)
	e.play_card(0)
	assert_eq(e.enemies[0].health, 20)
	assert_eq(K.count_events(e, CombatEvent.Type.PHASE_CHANGED), 1, "phase two triggers")


## Damage order: (base + M) x multiplier x Sequence Might x Weak, rounded once at the end (down with Weak).
func test_damage_order_rounds_once() -> void:
	var e: CombatEngine = _engine([_idle()], [K.card(0, [K.mult_dmg(1, C.MOONLIGHT)])])
	var passives := WitchPassives.new()
	passives.sequence_damage = {1: 1.25} as Dictionary[int, float]
	e.witch_passives = passives
	e.witch.add_status(K.weak_status(10), 1)
	e.gain_moonlight(2)
	e.play_card(0)
	# (1 + 2) x 2 = 6, x 1.25 = 7.5, x 0.9 = 6.75 -> 6 (rounding 7.5 first would give 7).
	assert_eq(_enemy_hits(e.event_log), [floori((1 + 2) * 2 * 1.25 * 0.9)] as Array[int])


## Card texts of the new effects.
func test_texts() -> void:
	assert_eq(K.multi_hit(4, C.SEQUENCE_POSITION).describe(), "Deal 4 damage (position + 1) times")
	assert_eq(K.mult_dmg(8, C.LIVING_ENEMY).describe(), "Deal 8 damage for each living enemy")
	assert_eq(K.mult_dmg(1, C.MOONLIGHT).describe(), "Deal 1 damage, multiplied by Moonlight")
	assert_eq(K.mult_dmg(2, C.MOONLIGHT, true).describe(), "Deal 2 damage, doubled each time it resolves this sequence, multiplied by Moonlight")
	assert_eq(K.moon(1).describe(), "Gain 1 Moonlight")
	assert_eq(K.moon(0, C.SEQUENCE_CARD, 1).describe(), "Gain 1 Moonlight per card in the sequence")
	assert_eq(K.double_moon().describe(), "Double your Moonlight")
	assert_eq(K.draw_per_moon(2).describe(), "Draw 1 card per 2 Moonlight")
	assert_eq(K.halve(3).describe(), "Spend 3 Moonlight: halve the enemy's current HP")
	assert_true(K.halve(3).uses_target())
	assert_false(K.moon(1).uses_target())
