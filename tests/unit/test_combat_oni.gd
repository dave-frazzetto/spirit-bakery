extends GutTest
## Oni's fight rules ([FamiliarRules], ADR a-familiar-s-fight-rules-travel-with-its-deck-into-the-combat-request):
## Haunt, the Fear meter, the health sacrifice and healing only the grey part. In-memory cards, enemies and rules;
## every expected number follows from the values set here.

const K = preload("res://tests/support/combat_test_kit.gd")
const R = Targeting.Rule


func _rules() -> FamiliarRules:
	var rules := FamiliarRules.new()
	rules.familiar = &"oni"
	rules.meter = FamiliarRules.Meter.FEAR
	rules.sacrifice = FamiliarRules.Sacrifice.HEALTH
	rules.heals_recent_loss_only = true
	rules.fear_cap = 10
	rules.fear_per_hit = 1
	rules.fear_per_sacrifice = 1
	rules.first_price = 1
	rules.price_step = 1
	rules.mana_per_sacrifice = 1
	return rules


func _ladder() -> CombatSettings:
	var settings := CombatSettings.new()
	settings.allow_same_cost = false
	settings.allow_same_kind = false
	settings.allow_descending = false
	return settings


func _engine(foes: Array[EnemyData], hand: Array[CardData] = [], health: int = 40) -> CombatEngine:
	var e: CombatEngine = K.engine(foes, hand, [], [], _ladder(), health)
	e.rules = _rules()
	e.mana = 99
	return e


func _idle(hp: int = 1000) -> EnemyData:
	return K.enemy(hp)


## An enemy that hits the witch once per entry of [param hits] every turn.
func _hitter(hits: Array[int], hp: int = 1000) -> EnemyData:
	var effects: Array[CardEffect] = []
	for hit: int in hits:
		effects.append(K.dmg(hit))
	return K.enemy(hp, [K.action(effects)] as Array[EnemyActionData])


func _haunt_status() -> HauntStatus:
	var haunt := HauntStatus.new()
	haunt.id = &"haunt"
	haunt.display_name = "Haunt"
	haunt.debuff = true
	haunt.persists = true
	return haunt


func _haunt(stacks: int) -> ApplyStatusEffect:
	return K.apply(_haunt_status(), R.INHERIT, stacks)


func _fear_gate(cost: int) -> SpendFearEffect:
	var gate := SpendFearEffect.new()
	gate.cost = cost
	return gate


## "Deal [param base]. Spend [param cost] Fear: deal [param better] instead."
func _spender(cost: int, base: int, better: int, card_cost: int = 0) -> CardData:
	var plain: DamageEffect = K.dmg(base)
	plain.unless_paid = true
	return K.card(card_cost, [_fear_gate(cost), plain, K.paid(K.dmg(better))] as Array[CardEffect])


func _cards(effects: Array[CardEffect], cost: int = 0) -> Array[CardData]:
	return [K.card(cost, effects)] as Array[CardData]


func _hits_on(e: CombatEngine, who: Combatant, from: int = 0) -> Array[int]:
	var out: Array[int] = []
	for event: CombatEvent in e.event_log.slice(from):
		if event.type == CombatEvent.Type.DAMAGE and event.target == who:
			out.append(event.amount)
	return out


func _haunt_on(who: Combatant) -> int:
	var status: StatusEffect = who.find_status_of(HauntStatus)
	return status.stacks if status != null else 0


#region Haunt
func test_haunt_deals_its_stack_then_halves_until_it_is_gone() -> void:
	var e: CombatEngine = _engine([_idle()], _cards([_haunt(12)]))
	var foe: Combatant = e.enemies[0]
	e.play_card(0)
	for turn: int in 6:
		e.end_turn()
	assert_eq(_hits_on(e, foe), [12, 6, 3, 1] as Array[int])
	assert_eq(foe.health, foe.max_health - 22)
	assert_null(foe.find_status_of(HauntStatus))


func test_haunt_adds_up_and_replays_apply_it_again() -> void:
	var e: CombatEngine = _engine([_idle()], [K.card(0, [_haunt(2)]), K.card(1, [])] as Array[CardData])
	e.play_card(0)
	assert_eq(_haunt_on(e.enemies[0]), 2)
	e.play_card(0)
	assert_eq(_haunt_on(e.enemies[0]), 4, "the replay applied it again")


func test_haunt_ignores_block_shield_and_frail() -> void:
	var e: CombatEngine = _engine([K.shielded_enemy(100, 2)], _cards([_haunt(8)]))
	var foe: Combatant = e.enemies[0]
	e.play_card(0)
	e.witch.add_status(K.frail_status(50), 1)
	foe.add_status(K.frail_status(50), 1)
	e.end_turn()
	assert_eq(foe.health, 92)
	assert_eq(foe.shield_charges, 2)
	# Block wears off at the start of the enemy turn anyway, so check the tick against block directly.
	foe.block = 30
	e._tick_haunt(foe)
	assert_eq(foe.health, 88)
	assert_eq(foe.block, 30)


func test_haunt_kills_before_the_enemy_acts() -> void:
	var e: CombatEngine = _engine([_hitter([7], 5), _idle()], _cards([_haunt(6)]))
	var foe: Combatant = e.enemies[0]
	e.play_card(0)
	e.end_turn()
	assert_false(foe.is_alive())
	assert_false(e.enemies.has(foe))
	assert_eq(e.witch.health, 40, "it never acted")


func test_haunt_that_kills_the_last_enemy_wins() -> void:
	var e: CombatEngine = _engine([_hitter([7], 5)], _cards([_haunt(6)]))
	e.play_card(0)
	e.end_turn()
	assert_eq(e.outcome, CombatEngine.Outcome.WON)


func test_haunt_ticks_on_a_sleeping_enemy_without_waking_it() -> void:
	var e: CombatEngine = _engine([_hitter([7])], _cards([_haunt(6), K.sleep_fx()]))
	var foe: Combatant = e.enemies[0]
	e.play_card(0)
	e.end_turn()
	assert_eq(foe.health, foe.max_health - 6)
	assert_eq(e.witch.health, 40, "it slept through its turn")
	assert_eq(K.count_events(e, CombatEvent.Type.WOKEN), 0)


func test_phase_two_cleanse_removes_haunt_and_the_tick_does_not_put_it_back() -> void:
	var data: EnemyData = K.enemy(20, [K.action([])] as Array[EnemyActionData])
	data.phase_two_at = 0.5
	data.phase_two_cleanses = true
	data.phase_two_actions = [K.action([])] as Array[EnemyActionData]
	var e: CombatEngine = _engine([data], _cards([_haunt(12)]))
	var foe: Combatant = e.enemies[0]
	e.play_card(0)
	e.end_turn()
	assert_eq(foe.phase, 2)
	assert_null(foe.find_status_of(HauntStatus))
	e.end_turn()
	assert_eq(foe.health, 8, "nothing ticks after the cleanse")


func test_a_haunt_tick_that_starts_phase_two_still_performs_the_shown_action() -> void:
	var data: EnemyData = K.enemy(20, [K.action([K.dmg(1)])] as Array[EnemyActionData])
	data.phase_two_at = 0.5
	data.phase_two_actions = [K.action([K.dmg(9)])] as Array[EnemyActionData]
	var e: CombatEngine = _engine([data], _cards([_haunt(12)]))
	e.play_card(0)
	e.end_turn()
	assert_eq(e.enemies[0].phase, 2)
	assert_eq(e.witch.health, 39, "the action it had shown")
	e.end_turn()
	assert_eq(e.witch.health, 30, "phase two's first action, shown for this turn")
#endregion


#region Fear
func test_only_hits_that_take_health_give_fear() -> void:
	var e: CombatEngine = _engine([_hitter([3, 3, 3])])
	e.witch.block = 3
	e.end_turn()
	assert_eq(e.fear, 2, "the blocked hit gave nothing")
	e.witch.shield_charges = 1
	e.end_turn()
	assert_eq(e.fear, 4, "the shielded hit gave nothing, and Fear lasted the turn")


func test_sacrificed_health_gives_fear_but_poison_and_spores_do_not() -> void:
	var spore: CardData = K.card(0, [K.dmg(2, R.SELF)], R.SELF, "Spore")
	var e: CombatEngine = _engine([_idle()], [K.card(0, []).with_spore(spore)] as Array[CardData])
	e.witch.add_status(K.poison_status(), 3)
	e.play_card(0)
	assert_lt(e.witch.health, 40, "the spore took health")
	assert_eq(e.fear, 0, "spore")
	e.sacrifice_health()
	assert_eq(e.fear, 1, "sacrifice")
	var before: int = e.witch.health
	e.end_turn()
	assert_lt(e.witch.health, before, "the poison took health")
	assert_eq(e.fear, 1, "poison")


func test_each_sacrifice_gives_one_fear_whatever_it_costs() -> void:
	var e: CombatEngine = _engine([_idle()])
	for uses: int in [1, 2, 3]:
		e.sacrifice_health()
		assert_eq(e.fear, uses)
	assert_eq(e.witch.health, 34, "1 + 2 + 3 health")


func test_fear_from_sacrifices_stops_at_the_cap() -> void:
	var e: CombatEngine = _engine([_idle()])
	e.rules.fear_cap = 2
	for use: int in 3:
		assert_true(e.sacrifice_health())
	assert_eq(e.fear, 2)


func test_fear_from_a_sacrifice_pays_for_a_card_in_the_same_turn() -> void:
	var e: CombatEngine = _engine([_idle()], [_spender(2, 3, 5)] as Array[CardData])
	e.sacrifice_health()
	e.sacrifice_health()
	e.play_card(0)
	assert_eq(_hits_on(e, e.enemies[0]), [5] as Array[int])
	assert_eq(e.fear, 0)


func test_rules_without_fear_per_sacrifice_give_none() -> void:
	var e: CombatEngine = _engine([_idle()])
	e.rules.fear_per_sacrifice = 0
	assert_true(e.sacrifice_health())
	assert_eq(e.fear, 0)


func test_fear_stops_at_the_cap() -> void:
	var e: CombatEngine = _engine([_hitter([1, 1, 1])])
	e.rules.fear_cap = 4
	e.end_turn()
	e.end_turn()
	assert_eq(e.fear, 4)


func test_cards_give_no_fear_and_oni_gains_no_moonlight() -> void:
	var e: CombatEngine = _engine([_idle()], _cards([K.dmg(1)]))
	e.play_card(0)
	assert_eq(e.fear, 0)
	assert_eq(e.moonlight(), 0)


func test_a_fear_spender_pays_once_and_stays_on_for_every_replay() -> void:
	var e: CombatEngine = _engine([_idle()], [_spender(2, 3, 5), K.card(1, [])] as Array[CardData])
	var foe: Combatant = e.enemies[0]
	e.fear = 5
	e.play_card(0)
	assert_eq(e.fear, 3)
	e.play_card(0)
	assert_eq(e.fear, 3, "the replay does not pay again")
	assert_eq(_hits_on(e, foe), [5, 5] as Array[int])


func test_short_on_fear_only_the_basic_effect_happens_for_good() -> void:
	var e: CombatEngine = _engine([_idle()], [_spender(2, 3, 5), K.card(1, [])] as Array[CardData])
	var foe: Combatant = e.enemies[0]
	e.fear = 1
	e.play_card(0)
	e.fear = 9
	e.play_card(0)
	assert_eq(e.fear, 9)
	assert_eq(_hits_on(e, foe), [3, 3] as Array[int])


func test_a_break_refunds_no_fear() -> void:
	var e: CombatEngine = _engine([_idle()], [_spender(2, 3, 5), K.card(3, [])] as Array[CardData])
	e.fear = 2
	e.play_card(0)
	e.play_card(0)
	assert_eq(K.count_events(e, CombatEvent.Type.SEQUENCE_BROKEN), 1, "the second card broke the sequence")
	assert_eq(e.fear, 0)


func test_the_spend_text_says_instead() -> void:
	assert_eq(_spender(2, 3, 5).get_rules_text(), "Deal 3 damage. Spend 2 Fear: Deal 5 damage instead")
#endregion


#region Health sacrifice
func test_the_price_rises_and_resets_each_turn() -> void:
	var e: CombatEngine = _engine([_idle()])
	e.mana = 0
	for price: int in [1, 2, 3]:
		assert_eq(e.health_price(), price)
		assert_true(e.sacrifice_health())
	assert_eq(e.mana, 3)
	assert_eq(e.witch.health, 34)
	e.end_turn()
	assert_eq(e.health_price(), 1)


func test_a_sacrifice_never_goes_below_one_health() -> void:
	var e: CombatEngine = _engine([_idle()], [], 4)
	assert_true(e.sacrifice_health())
	assert_true(e.sacrifice_health())
	assert_eq(e.witch.health, 1)
	assert_false(e.can_sacrifice_health())
	assert_false(e.sacrifice_health())
	assert_eq(e.witch.health, 1)


func test_a_sacrifice_is_not_a_hit() -> void:
	var e: CombatEngine = _engine([_idle()])
	e.witch.block = 5
	e.witch.shield_charges = 1
	e.sacrifice_health()
	assert_eq(e.witch.health, 39)
	assert_eq(e.witch.block, 5)
	assert_eq(e.witch.shield_charges, 1)


func test_cards_cannot_be_sacrificed() -> void:
	var e: CombatEngine = _engine([_idle()], _cards([]))
	assert_false(e.can_sacrifice(0))
	assert_false(e.sacrifice_card(0))


func test_the_turn_does_not_end_while_health_can_still_buy_a_card() -> void:
	var e: CombatEngine = K.auto_end(_engine([_idle()], [K.card(2, [])] as Array[CardData], 4))
	e.mana = 0
	assert_true(e.has_playable_card(), "1 + 2 health buys 2 mana")
	e.sacrifice_health()
	assert_eq(e.turn, 1)
	e.sacrifice_health()
	assert_eq(e.turn, 1)
	assert_true(e.play_card(0))


func test_the_turn_ends_when_health_cannot_buy_enough() -> void:
	var e: CombatEngine = K.auto_end(_engine([_idle()], [K.card(2, []), K.card(1, [])] as Array[CardData], 2))
	e.mana = 1
	assert_true(e.play_card(1))
	assert_eq(e.turn, 2, "2 health buys only 1 mana, one short of the cost 2 card")


func test_the_turn_ends_when_a_sacrifice_could_only_give_fear() -> void:
	var e: CombatEngine = K.auto_end(_engine([_idle()], [_spender(1, 3, 5, 5), K.card(1, [])] as Array[CardData], 3))
	e.mana = 1
	assert_true(e.can_sacrifice_health())
	assert_true(e.play_card(1))
	assert_eq(e.turn, 2, "the Fear would light the spender, but its cost is out of reach")
#endregion


#region Healing
func test_a_heal_refills_only_the_grey_part() -> void:
	var e: CombatEngine = _engine([_hitter([7])], [], 20)
	e.end_turn()
	e.sacrifice_health()
	e.sacrifice_health()
	assert_eq(e.recent_loss, 10, "7 from the enemy, 1 + 2 sacrificed")
	e.hand = _cards([K.heal(4)])
	e.play_card(0)
	assert_eq(e.witch.health, 14)
	assert_eq(e.recent_loss, 6)
	e.hand = _cards([K.heal(50)])
	e.play_card(0)
	assert_eq(e.witch.health, 20, "never more than the grey part")
	assert_eq(e.recent_loss, 0)


func test_a_heal_does_not_reset_the_sacrifice_price() -> void:
	var e: CombatEngine = _engine([_idle()], _cards([K.heal(5)]))
	e.sacrifice_health()
	e.play_card(0)
	assert_eq(e.health_price(), 2)


func test_ending_the_turn_clears_the_grey_part() -> void:
	var e: CombatEngine = _engine([_idle()], [], 20)
	e.sacrifice_health()
	e.end_turn()
	assert_eq(e.recent_loss, 0)
	e.hand = _cards([K.heal(5)])
	e.play_card(0)
	assert_eq(e.witch.health, 19)


func test_poison_at_the_end_of_the_turn_counts_for_the_next() -> void:
	var e: CombatEngine = _engine([_idle()], [], 20)
	e.witch.add_status(K.poison_status(), 3)
	e.end_turn()
	assert_eq(e.recent_loss, 3)


func test_replays_heal_again() -> void:
	var e: CombatEngine = _engine([_hitter([9])], [], 30)
	e.end_turn()
	e.mana = 99
	e.hand = [K.card(0, [K.heal(2)]), K.card(1, [])] as Array[CardData]
	e.play_card(0)
	e.play_card(0)
	assert_eq(e.witch.health, 25)
	assert_eq(e.recent_loss, 5)


func test_enemies_heal_as_before() -> void:
	var mend: EnemyActionData = K.action([K.heal(6)], R.SELF)
	var e: CombatEngine = _engine([K.enemy(30, [mend] as Array[EnemyActionData])])
	e.enemies[0].health = 10
	e.end_turn()
	assert_eq(e.enemies[0].health, 16)


func test_without_rules_healing_and_the_meter_are_obi_s() -> void:
	var e: CombatEngine = K.engine([_idle()], _cards([K.heal(5)]), [], [], _ladder(), 20)
	e.mana = 9
	e.play_card(0)
	assert_eq(e.witch.health, 25)
	assert_eq(e.moonlight(), e.settings.moonlight_per_resolution)
	assert_false(e.can_sacrifice_health())
#endregion


#region Clones, view and bots
func test_a_preview_leaves_the_fight_alone_and_reads_the_spend() -> void:
	var e: CombatEngine = _engine([_idle()], [_spender(2, 3, 5)] as Array[CardData])
	e.fear = 4
	var preview: PlayOutcomePreview = e.preview_play_outcome(0)
	assert_eq(preview.fear_before, 4)
	assert_eq(preview.fear_after, 2)
	assert_eq(preview.enemies[0].health_lost, 5)
	assert_eq(e.fear, 4)


func test_a_clone_keeps_the_oni_state() -> void:
	var e: CombatEngine = _engine([_hitter([4])])
	e.end_turn()
	e.sacrifice_health()
	var copy: CombatEngine = e.clone()
	assert_eq([copy.fear, copy.health_sacrifices, copy.recent_loss, copy.health_price()],
			[e.fear, e.health_sacrifices, e.recent_loss, e.health_price()])
	assert_eq(copy.rules, e.rules)


func test_the_shown_state_matches_after_replaying_the_events() -> void:
	var request := CombatRequest.new()
	request.encounter = EncounterData.new()
	request.encounter.enemies = [_hitter([3, 2])] as Array[EnemyData]
	var attack: CardData = K.card(1, [_haunt(5), K.heal(2)])
	request.deck = [_spender(1, 1, 2), attack, _spender(1, 1, 2), attack, attack, attack] as Array[CardData]
	request.rules = _rules()
	request.rng_seed = 3
	var settings: CombatSettings = _ladder()
	settings.auto_end_turn = false
	var e := CombatEngine.new()
	e.setup_from_request(request, settings)
	var shown: CombatViewState = CombatViewState.from_engine(e)
	e.start()
	for turn: int in 4:
		e.sacrifice_health()
		if not e.hand.is_empty():
			e.play_card(0)
		for event: CombatEvent in e.take_events():
			shown.apply(event)
		assert_eq(shown.diff_against(e), "", "turn %d" % turn)
		e.end_turn()


func test_no_bot_burns_health_for_nothing() -> void:
	for policy: CombatBot.Policy in [CombatBot.Policy.GREEDY, CombatBot.Policy.RANDOM, CombatBot.Policy.STRONG]:
		var e: CombatEngine = _engine([_idle()], [K.card(0, [K.dmg(1)])] as Array[CardData])
		CombatBot.new(policy).play_turn(e)
		assert_eq(K.count_events(e, CombatEvent.Type.HEALTH_SACRIFICED), 0, "policy %d" % policy)


func test_the_random_bot_never_pays_health_without_playing_the_card() -> void:
	for seed_value: int in 20:
		var e: CombatEngine = _engine([_idle()], [K.card(2, [K.dmg(1)])] as Array[CardData])
		e.mana = 1
		var bot := CombatBot.new(CombatBot.Policy.RANDOM)
		bot.rng.seed = seed_value
		bot.play_turn(e)
		if K.count_events(e, CombatEvent.Type.HEALTH_SACRIFICED) > 0:
			assert_eq(K.count_events(e, CombatEvent.Type.CARD_PLAYED), 1, "seed %d" % seed_value)


func test_bots_pay_health_for_a_card_worth_it() -> void:
	for policy: CombatBot.Policy in [CombatBot.Policy.GREEDY, CombatBot.Policy.STRONG]:
		var e: CombatEngine = _engine([_idle(20)], [K.card(1, [K.dmg(20)])] as Array[CardData])
		e.mana = 0
		CombatBot.new(policy).play_turn(e)
		assert_eq(e.outcome, CombatEngine.Outcome.WON, "policy %d" % policy)


func test_the_planner_sacrifices_for_fear_when_the_turn_gets_better() -> void:
	for per_sacrifice: int in [0, 1]:
		var e: CombatEngine = _engine([_idle(20)], [_spender(2, 3, 20)] as Array[CardData])
		e.rules.fear_per_sacrifice = per_sacrifice
		assert_false(e.health_sacrifice_useful(), "mana buys nothing here")
		CombatBot.new(CombatBot.Policy.STRONG).play_turn(e)
		assert_eq(K.count_events(e, CombatEvent.Type.HEALTH_SACRIFICED), 2 * per_sacrifice)
		assert_eq(e.outcome == CombatEngine.Outcome.WON, per_sacrifice == 1)


func test_the_random_bot_plays_whole_oni_fights() -> void:
	var sacrifices: int = 0
	for seed_value: int in 20:
		var request := CombatRequest.new()
		request.encounter = EncounterData.new()
		request.encounter.enemies = [_hitter([3, 2], 30)] as Array[EnemyData]
		var attack: CardData = K.card(1, [K.dmg(4), _haunt(2)])
		var big: CardData = K.card(4, [K.dmg(9)])
		request.deck = [_spender(1, 2, 6, 1), attack, big, _spender(2, 3, 9, 2), attack, big, attack, attack] as Array[CardData]
		request.rules = _rules()
		request.rng_seed = seed_value
		var e := CombatEngine.new()
		e.setup_from_request(request, _ladder())
		e.start()
		CombatBot.new(CombatBot.Policy.RANDOM, seed_value).play_fight(e)
		assert_true(e.is_over(), "seed %d" % seed_value)
		assert_between(e.fear, 0, e.rules.fear_cap)
		sacrifices += K.count_events(e, CombatEvent.Type.HEALTH_SACRIFICED)
	assert_gt(sacrifices, 0, "some fight paid health")
#endregion


#region Content invariants
## Whatever the numbers: Oni's cards are hers and stay out of Obi's rewards, her decks carry rules and only her cards,
## and every one of them plays.
func test_oni_content_is_well_formed() -> void:
	for path: String in ["res://data/decks/oni_starter.tres", "res://data/decks/oni_test.tres"]:
		var deck: DeckData = load(path) as DeckData
		assert_not_null(deck.rules, "%s carries Oni's rules" % path)
		assert_false(deck.cards.is_empty())
		for card: CardData in deck.cards:
			assert_eq(card.school, CardData.School.ONI, card.resource_path)
			assert_false(card.in_reward_pool, card.resource_path)
			var e: CombatEngine = K.engine([_idle()], [card] as Array[CardData])
			e.rules = deck.rules
			e.fear = deck.rules.fear_cap
			e.mana = 99
			assert_true(e.play_card(0), card.resource_path)
#endregion
