extends GutTest
## The two-phase fight (SDD 15): a phase two that waits for the enemy's next turn (stunned), a partner that appears in
## front with it, the familiar swallowed while the partner lives, and what each death ends. In-memory cards and enemies;
## the numbers follow from the fixture below. Obi's Moonlight and the Oni's Fear follow the same rules.

const K = preload("res://tests/support/combat_test_kit.gd")
const R = Targeting.Rule
const T = CombatEvent.Type

const BODY_HP := 100
const EYE_HP := 30


func _eye(actions: Array[EnemyActionData] = []) -> EnemyData:
	if actions.is_empty():
		actions = [K.action([K.dmg(2), K.attack_bonus_fx(1)], R.OPPONENT_FRONT, "Gaze"),
				K.action([K.dmg(1), K.dmg(1), K.attack_bonus_fx(1)], R.OPPONENT_FRONT, "Flicker")]
	return K.enemy(EYE_HP, actions, "Eye")


func _body(eye: EnemyData = _eye()) -> EnemyData:
	var d: EnemyData = K.enemy(BODY_HP, [K.action([K.dmg(1)], R.OPPONENT_FRONT, "Crush"), K.action([K.blk(3)], R.SELF, "Harden")], "Body")
	var shelter: EnemyActionData = K.action([K.shield_fx(1, R.ALLY_FRONT)], R.OPPONENT_FRONT, "Shelter")
	shelter.only_with_partner = true
	d.phase_two_at = 0.5
	d.phase_two_cleanses = false
	d.phase_two_waits = true
	d.phase_two_partner = eye
	d.phase_two_swallows_familiar = true
	d.phase_two_actions = [K.action([K.dmg(1)], R.OPPONENT_FRONT, "Strike"), K.action([K.blk(3)], R.SELF, "Guard"), shelter]
	return d


## "Deal 1. Spend 1: deal [param better] instead." for the familiar of the fight.
func _spender(oni: bool, better: int = 5, cost: int = 0) -> CardData:
	var plain: DamageEffect = K.dmg(1)
	plain.unless_paid = true
	var gate: SpendMoonlightEffect = SpendFearEffect.new() if oni else K.spend(1)
	gate.cost = 1
	return K.card(cost, [gate, plain, K.paid(K.dmg(better))] as Array[CardEffect], R.OPPONENT_FRONT, "Spender")


func _hit(amount: int, cost: int = 0, rule: Targeting.Rule = R.OPPONENT_FRONT) -> CardData:
	return K.card(cost, [K.dmg(amount)] as Array[CardEffect], rule, "Hit")


func _engine(hand: Array[CardData] = [], oni: bool = false, foe: EnemyData = _body()) -> CombatEngine:
	var s := CombatSettings.new()
	s.allow_same_cost = false
	s.allow_same_kind = false
	s.allow_descending = false
	var e: CombatEngine = K.engine([foe], hand, [], [], s, 400)
	e.witch.max_health = 400
	e.witch.health = 400
	if oni:
		var rules := FamiliarRules.new()
		rules.familiar = &"oni"
		rules.meter = FamiliarRules.Meter.FEAR
		rules.sacrifice = FamiliarRules.Sacrifice.HEALTH
		rules.fear_cap = 10
		rules.fear_per_sacrifice = 1
		rules.first_price = 1
		rules.price_step = 1
		rules.mana_per_sacrifice = 1
		e.rules = rules
	e.mana = 99
	return e


## A fight whose body just changed: the eye is out, it is the player's turn with [param hand].
func _phase_two(hand: Array[CardData] = [], oni: bool = false, foe: EnemyData = _body()) -> CombatEngine:
	var e: CombatEngine = _engine([_hit(BODY_HP / 2)], oni, foe)
	e.play_card(0)
	e.end_turn()
	e.hand = hand.duplicate()
	e.mana = 99
	return e


func _fill(e: CombatEngine, oni: bool) -> void:
	if oni:
		e.gain_fear()
	else:
		e.gain_moonlight(2)


func _meter(e: CombatEngine, oni: bool) -> int:
	return e.fear if oni else e.moonlight()


func _types(e: CombatEngine, from: int) -> Array[CombatEvent.Type]:
	var out: Array[CombatEvent.Type] = []
	for event: CombatEvent in e.event_log.slice(from):
		out.append(event.type)
	return out


func _kill(e: CombatEngine, who: Combatant) -> void:
	EffectContext.new(e, e.witch, R.OPPONENT_FRONT).lose_health(who, who.health)


#region The stun
func test_the_threshold_stuns_and_the_turn_goes_on() -> void:
	for oni: bool in [false, true]:
		var e: CombatEngine = _engine([_hit(10), _spender(oni, 5, 1)], oni)
		var body: Combatant = e.enemies[0]
		body.health = BODY_HP / 2 + 10
		_fill(e, oni)
		e.play_card(0)
		assert_true(body.stunned)
		assert_eq(body.phase, 1, "it has not changed yet")
		assert_null(e.get_intent(body), "no intent")
		assert_eq(e.intended_attack(body), 0)
		assert_eq(K.count_events(e, T.STUNNED), 1)
		assert_eq(e.enemies.size(), 1)
		var before: int = body.health
		e.play_card(0)
		assert_true(e.sequence.entries[-1].gate_paid, "spend cards still work")
		assert_eq(before - body.health, 5 + 10, "the sequence replays and the damage counts")


func test_above_the_threshold_nothing_happens_and_exactly_half_stuns_once() -> void:
	var e: CombatEngine = _engine([_hit(BODY_HP / 2 - 1), _hit(1, 5), _hit(1, 9)])
	e.play_card(0)
	assert_false(e.enemies[0].stunned)
	e.sequence.entries.clear()
	e.play_card(0)
	assert_true(e.enemies[0].stunned)
	e.play_card(0)
	assert_eq(K.count_events(e, T.STUNNED), 1)


func test_a_stunned_body_can_be_killed_before_it_changes() -> void:
	var e: CombatEngine = _engine([_hit(BODY_HP / 2), _hit(BODY_HP, 1)])
	e.play_card(0)
	e.play_card(0)
	assert_eq(e.outcome, CombatEngine.Outcome.WON)
	assert_eq(K.count_events(e, T.FAMILIAR_SWALLOWED), 0)


func test_without_waiting_phase_two_still_starts_at_the_hit() -> void:
	var foe: EnemyData = _body()
	foe.phase_two_waits = false
	var e: CombatEngine = _engine([_hit(BODY_HP / 2)], false, foe)
	e.play_card(0)
	assert_eq(e.enemies.size(), 2)
	assert_eq(K.count_events(e, T.STUNNED), 0)
#endregion


#region The change
func test_the_enemy_turn_after_the_stun_is_only_the_change() -> void:
	for oni: bool in [false, true]:
		var e: CombatEngine = _engine([_hit(BODY_HP / 2 + 3)], oni)
		var body: Combatant = e.enemies[0]
		e.play_card(0)
		var frail: FrailStatus = K.frail_status()
		frail.persists = true
		body.add_status(frail, 3)
		var at: int = e.event_log.size()
		e.end_turn()
		assert_eq(e.witch.health, 400, "nobody acted")
		assert_eq(body.health, BODY_HP / 2 - 3, "the body keeps its health")
		assert_true(body.find_status_of(FrailStatus) != null, "statuses stay")
		assert_eq(body.phase, 2)
		assert_false(body.stunned)
		assert_eq(e.enemies.size(), 2)
		var eye: Combatant = e.enemies[0]
		assert_eq([eye.health, e.enemies[1]], [EYE_HP, body], "the eye is in front, with full health")
		assert_eq(e.aim, eye)
		assert_eq(e.get_intent(eye).display_name, "Gaze")
		assert_eq(e.get_intent(body).display_name, "Strike")
		assert_true(e.familiar_swallowed())
		var types: Array[CombatEvent.Type] = _types(e, at)
		assert_lt(types.find(T.PHASE_CHANGED), types.find(T.FAMILIAR_SWALLOWED))
		assert_lt(types.find(T.FAMILIAR_SWALLOWED), types.find(T.ENEMY_SPAWNED))
		assert_lt(types.find(T.ENEMY_SPAWNED), types.find(T.AIM_CHANGED))


func test_the_change_clears_swell_and_shield_only_when_the_data_says_so() -> void:
	for clears: bool in [false, true]:
		var foe: EnemyData = _body()
		foe.phase_two_clears_bonuses = clears
		var e: CombatEngine = _engine([], false, foe)
		var body: Combatant = e.enemies[0]
		body.attack_bonus = 3
		body.shield_charges = 2
		var shown: CombatViewState = CombatViewState.from_engine(e)
		e.take_events()
		var from: int = e.event_log.size()
		e.enter_phase_two(body)
		assert_eq(body.attack_bonus, 0 if clears else 3)
		assert_eq(body.shield_charges, 0 if clears else 2)
		assert_eq(_types(e, from).has(T.ATTACK_BONUS_CHANGED), clears)
		assert_eq(_types(e, from).has(T.SHIELD_CHANGED), clears)
		for event: CombatEvent in e.event_log.slice(from):
			shown.apply(event)
		assert_eq(shown.shown[body].attack_bonus, body.attack_bonus)
		assert_eq(shown.shown[body].shield_charges, body.shield_charges)


func test_both_act_from_the_next_enemy_turn_and_the_eye_grows() -> void:
	var e: CombatEngine = _phase_two()
	var hits: Array[int] = []
	for turn: int in 4:
		var before: int = e.witch.health
		var body_hits: int = 1 if e.get_intent(e.enemies[1]).display_name == "Strike" else 0
		e.end_turn()
		hits.append(before - e.witch.health - body_hits)
	# Gaze 2, Flicker (1+1) x2, Gaze 2+2, Flicker (1+3) x2.
	assert_eq(hits, [2, 4, 4, 8] as Array[int])


func test_haunt_that_stuns_on_the_enemy_turn_changes_right_there() -> void:
	var e: CombatEngine = _engine([_hit(BODY_HP / 2 - 1)], true)
	var haunt := HauntStatus.new()
	haunt.id = &"haunt"
	haunt.debuff = true
	haunt.persists = true
	e.play_card(0)
	e.enemies[0].add_status(haunt, 4)
	e.end_turn()
	assert_eq(e.enemies.size(), 2)
	assert_eq(e.witch.health, 400, "no action of the body")
	assert_eq(e.enemies[1].find_status_of(HauntStatus).stacks, 2)


func test_a_body_stunned_in_its_own_turn_stays_stunned_for_the_player_s_turn() -> void:
	var foe: EnemyData = _body()
	foe.actions = [K.action([K.dmg(1), K.dmg(2, R.SELF)])]
	var e: CombatEngine = _engine([_hit(BODY_HP / 2 - 1)], false, foe)
	e.play_card(0)
	e.end_turn()
	assert_true(e.enemies[0].stunned)
	assert_eq(e.enemies.size(), 1)
	e.end_turn()
	assert_eq(e.enemies.size(), 2)


func test_a_sleeping_stunned_body_changes_all_the_same() -> void:
	var e: CombatEngine = _engine([_hit(BODY_HP / 2)])
	e.play_card(0)
	e.enemies[0].add_status(K.sleep_status(), 1)
	e.end_turn()
	assert_eq(e.enemies.size(), 2)


func test_with_no_room_for_the_partner_nothing_is_swallowed() -> void:
	var e: CombatEngine = _engine([_hit(BODY_HP / 2)])
	e.settings.max_living_enemies = 1
	e.play_card(0)
	e.end_turn()
	assert_eq(e.enemies.size(), 1)
	assert_false(e.familiar_swallowed())
	assert_eq(K.count_events(e, T.FAMILIAR_SWALLOWED), 0)
	assert_eq(e.enemies[0].phase, 2)
#endregion


#region Swallowed
func test_no_card_can_spend_while_the_familiar_is_swallowed() -> void:
	for oni: bool in [false, true]:
		var e: CombatEngine = _phase_two([_spender(oni)], oni)
		_fill(e, oni)
		var held: int = _meter(e, oni)
		assert_gt(held, 0, "the meter still fills")
		assert_false(e.hand[0].can_pay_spend(e.live_info(e.hand[0])), "the card shows it unlit")
		var eye: Combatant = e.enemies[0]
		e.play_card(0)
		assert_false(e.sequence.entries[-1].gate_paid)
		assert_eq(EYE_HP - eye.health, 1, "its plain effect only")
		assert_gte(_meter(e, oni), held, "nothing was paid (a play may add to it)")


func test_moon_phase_links_still_pay_while_swallowed() -> void:
	var phase: CardData = K.card(1, [], R.SELF, "Phase")
	phase.moon_phase = true
	phase.moon_phase_cost = 1
	var e: CombatEngine = _phase_two([phase, _hit(1, 5)])
	e.gain_moonlight(1)
	e.play_card(0)
	e.play_card(0)
	assert_eq(e.sequence.entries.size(), 2, "the paid link holds")
	assert_eq(e.sequence.entries[0].locked, 1, "paid as always")


func test_the_health_sacrifice_still_gives_fear_while_swallowed() -> void:
	var e: CombatEngine = _phase_two([], true)
	e.mana = 0
	assert_true(e.sacrifice_health())
	assert_eq([e.fear, e.mana], [1, 1])


func test_the_eye_dead_frees_the_familiar_but_leaves_played_cards_unlit() -> void:
	for oni: bool in [false, true]:
		var e: CombatEngine = _phase_two([_spender(oni), _hit(EYE_HP, 1), _spender(oni, 5, 2)], oni)
		_fill(e, oni)
		var body: Combatant = e.enemies[1]
		e.play_card(0)
		var first: SequenceEntry = e.sequence.entries[0]
		e.play_card(0)
		assert_eq(e.enemies, [body] as Array[Combatant])
		assert_eq(e.aim, body, "the aim falls back")
		assert_false(e.familiar_swallowed())
		assert_eq(K.count_events(e, T.FAMILIAR_FREED), 1)
		_fill(e, oni)
		e.play_card(0)
		assert_true(e.sequence.entries[-1].gate_paid, "lit from now on")
		assert_false(first.gate_paid, "the one already played stays unlit")
#endregion


#region Deaths
func test_the_partner_action_leaves_the_loop_with_the_partner() -> void:
	# The index of the body's next action when the eye dies -> the action it shows after.
	for shown: Array in [["Strike", "Strike"], ["Guard", "Guard"], ["Shelter", "Strike"]]:
		var e: CombatEngine = _phase_two()
		var body: Combatant = e.enemies[1]
		while e.get_intent(body).display_name != shown[0]:
			e.end_turn()
		_kill(e, e.enemies[0])
		assert_eq(e.get_intent(body).display_name, shown[1])
		var seen: Array[String] = []
		for turn: int in 4:
			seen.append(e.get_intent(body).display_name)
			e.end_turn()
		assert_does_not_have(seen, "Shelter")
		assert_has(seen, "Guard")


func test_shelter_gives_the_eye_the_shield() -> void:
	var e: CombatEngine = _phase_two()
	var body: Combatant = e.enemies[1]
	while e.get_intent(body).display_name != "Shelter":
		e.end_turn()
	e.end_turn()
	assert_eq([e.enemies[0].shield_charges, body.shield_charges], [1, 0])


func test_a_partner_action_shown_is_skipped_when_the_eye_dies_first_in_that_turn() -> void:
	# The eye hits itself on its own turn, before the body's Shelter.
	var e: CombatEngine = _phase_two([], false, _body(_eye([K.action([K.dmg(1)]), K.action([K.dmg(1)]), K.action([K.dmg(EYE_HP, R.SELF)])])))
	var body: Combatant = e.enemies[1]
	while e.get_intent(body).display_name != "Shelter":
		e.end_turn()
	var before: int = e.witch.health
	e.end_turn()
	assert_eq(e.enemies, [body] as Array[Combatant])
	assert_eq(body.shield_charges, 0)
	assert_eq(e.witch.health, before, "it does nothing instead of an action nobody saw")
	assert_eq(e.get_intent(body).display_name, "Strike")


func test_the_body_dead_wins_at_once_and_takes_the_eye_along() -> void:
	for oni: bool in [false, true]:
		var e: CombatEngine = _phase_two([], oni)
		var eye: Combatant = e.enemies[0]
		_kill(e, e.enemies[1])
		assert_eq(e.outcome, CombatEngine.Outcome.WON)
		assert_false(eye.is_alive())
		assert_eq(e.enemies.size(), 0)
		assert_eq(K.count_events(e, T.ENEMY_DIED), 2)
		assert_eq(K.count_events(e, T.FAMILIAR_FREED), 1)


func test_the_witch_dead_loses_with_the_familiar_still_inside() -> void:
	var e: CombatEngine = _phase_two()
	e.witch.health = 1
	e.end_turn()
	assert_eq(e.outcome, CombatEngine.Outcome.LOST)


func test_win_now_ends_every_stage_of_the_fight() -> void:
	var stunned: CombatEngine = _engine([_hit(BODY_HP / 2)])
	stunned.play_card(0)
	var alone: CombatEngine = _phase_two()
	_kill(alone, alone.enemies[0])
	for e: CombatEngine in [_engine(), stunned, _phase_two(), alone] as Array[CombatEngine]:
		e.win_now()
		assert_eq(e.outcome, CombatEngine.Outcome.WON)
		assert_eq(e.enemies.size(), 0)
		assert_false(e.familiar_swallowed())
		assert_eq(K.count_events(e, T.FAMILIAR_SWALLOWED), K.count_events(e, T.FAMILIAR_FREED))
#endregion


#region Cards that touch both
func test_a_sweep_hits_both() -> void:
	var e: CombatEngine = _phase_two([_hit(4, 0, R.OPPONENT_ALL)])
	var health: Array[int] = [e.enemies[0].health, e.enemies[1].health]
	e.play_card(0)
	assert_eq([e.enemies[0].health, e.enemies[1].health], [health[0] - 4, health[1] - 4])


func test_a_sweep_that_kills_both_ends_the_fight_once() -> void:
	var e: CombatEngine = _phase_two([_hit(BODY_HP, 0, R.OPPONENT_ALL)])
	e.play_card(0)
	assert_eq(e.outcome, CombatEngine.Outcome.WON)
	assert_eq(K.count_events(e, T.ENEMY_DIED), 2)


func test_tempt_makes_each_hurt_the_other() -> void:
	for tempted: int in [0, 1]:
		var foe: EnemyData = _body(_eye([K.action([K.dmg(4)])]))
		foe.phase_two_actions[0] = K.action([K.dmg(4)])
		var e: CombatEngine = _phase_two([], false, foe)
		var other: Combatant = e.enemies[1 - tempted]
		var before: int = other.health
		e.enemies[tempted].add_status(K.tempt_status(), 1)
		e.end_turn()
		assert_eq(before - other.health, 2, "half of its hit")


func test_eclipse_halves_the_eye() -> void:
	var e: CombatEngine = _phase_two([K.card(0, [K.halve()] as Array[CardEffect])])
	e.play_card(0)
	assert_eq(e.enemies[0].health, EYE_HP / 2)
#endregion


#region Copies, playback and bots
func test_a_copy_of_the_fight_keeps_its_own_partner() -> void:
	var e: CombatEngine = _phase_two()
	var sim: CombatEngine = e.clone()
	assert_eq(sim.enemies[1].partner, sim.enemies[0])
	_kill(sim, sim.enemies[0])
	assert_false(sim.familiar_swallowed())
	assert_true(e.familiar_swallowed())
	var stunned: CombatEngine = _engine([_hit(BODY_HP / 2)])
	stunned.play_card(0)
	assert_true(stunned.clone().enemies[0].stunned)


func test_the_shown_state_follows_every_event() -> void:
	for oni: bool in [false, true]:
		var e: CombatEngine = _engine([_hit(BODY_HP / 2)], oni)
		var state: CombatViewState = CombatViewState.from_engine(e)
		e.take_events()
		state.intents[e.enemies[0]] = e.get_intent(e.enemies[0])
		var steps: Array[Callable] = [e.play_card.bind(0), e.end_turn, e.end_turn,
				func() -> void: _kill(e, e.enemies[0]), e.end_turn, func() -> void: _kill(e, e.enemies[0])]
		for i: int in steps.size():
			steps[i].call()
			for event: CombatEvent in e.take_events():
				state.apply(event)
			assert_eq(state.diff_against(e), "", "step %d" % i)
			assert_eq(state.familiar_swallowed, i in [1, 2])
		assert_true(state.won)


func test_the_preview_shows_a_swallowed_spender_unlit_without_a_price_to_reach() -> void:
	var e: CombatEngine = _phase_two([_spender(false)])
	var preview: PlayOutcomePreview = e.preview_play_outcome(0)
	assert_eq(preview.moonlight_needed, 0)


func test_the_bots_play_the_fight_to_its_end() -> void:
	for oni: bool in [false, true]:
		for policy: CombatBot.Policy in [CombatBot.Policy.GREEDY, CombatBot.Policy.RANDOM]:
			var enc := EncounterData.new()
			enc.enemies = [_body()]
			var deck: Array[CardData] = []
			for i: int in 6:
				deck.append_array([_hit(6), K.card(1, [K.blk(6)] as Array[CardEffect], R.SELF), _spender(oni, 9, 2)] as Array[CardData])
			var e := CombatEngine.new()
			e.setup(enc, deck, 200, 200, 5, CombatSettings.new())
			if oni:
				e.rules = _engine([], true).rules
			e.start()
			CombatBot.new(policy, 3).play_fight(e)
			assert_true(e.is_over(), "policy %d ends the fight" % policy)


func test_reaching_the_threshold_is_no_setback_for_the_bots() -> void:
	var e: CombatEngine = _engine()
	assert_eq(e.enemies[0].pending_health(), EYE_HP)
	e = _phase_two()
	assert_eq(e.enemies[1].pending_health(), 0)
#endregion


## Sim option `focus`: free leaves every aim to the search, body and eye send every aimable play at that enemy.
func test_the_planner_can_be_told_whom_to_go_for_while_the_partner_lives() -> void:
	for focus: CombatPlanner.Focus in [CombatPlanner.Focus.OWNER, CombatPlanner.Focus.PARTNER]:
		var e: CombatEngine = _phase_two([_hit(3)])
		var planner := CombatPlanner.new()
		assert_null(planner.focus_target(e), "free by default")
		planner.focus = focus
		var body: Combatant = e.enemies.filter(func(c: Combatant) -> bool: return c.partner != null)[0]
		var wanted: Combatant = body if focus == CombatPlanner.Focus.OWNER else body.partner
		assert_eq(planner.focus_target(e), wanted)
		var before: int = wanted.health
		for step: Dictionary in planner.plan(e, RandomNumberGenerator.new()):
			if int(step["type"]) == CombatAction.Type.PLAY:
				e.play_card(e.hand.find(step["card"]), CombatPlanner.target_of(e, step))
		assert_lt(wanted.health, before, "the hit lands on the wanted enemy")
	assert_null(_focused(CombatPlanner.Focus.OWNER).focus_target(_engine()), "no partner yet: nothing to choose")


func _focused(focus: CombatPlanner.Focus) -> CombatPlanner:
	var planner := CombatPlanner.new()
	planner.focus = focus
	return planner
