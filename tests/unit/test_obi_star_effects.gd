extends GutTest
## The effects of Obi's later stars (PRD familiar-constellations): max Moonlight, the low-health percent, Shellbreaker, Obi's Paw,
## Blaze, Second Wind in the combat engine; the sums of FamiliarModifiers; Bone Hoard, Lucky Basket, Keen Eye and
## Second Wind in the run. In-memory fixtures only, no designer data values.

const Kit = preload("res://tests/support/combat_test_kit.gd")


func _engine(passives: WitchPassives, hand: Array[CardData], foes: Array[EnemyData] = [], health: int = 40) -> CombatEngine:
	var enc := EncounterData.new()
	enc.enemies = foes if not foes.is_empty() else ([Kit.enemy(500)] as Array[EnemyData])
	var own := CombatSettings.new()
	own.auto_end_turn = false
	# The meter's own +1 per resolution is off: these tests read what the stars add.
	own.moonlight_per_resolution = 0
	var e := CombatEngine.new()
	e.setup(enc, [] as Array[CardData], health, 40, 7, own)
	e.witch_passives = passives
	e.start()
	e.hand = hand.duplicate()
	e.mana = 99
	return e


func _hit(cost: int, amount: int = 4) -> CardData:
	return Kit.card(cost, [Kit.dmg(amount)] as Array[CardEffect])


## Damage of the first DAMAGE event of the events recorded after [param from].
func _first_damage(e: CombatEngine, from: int) -> int:
	for i: int in range(from, e.event_log.size()):
		if e.event_log[i].type == CombatEvent.Type.DAMAGE:
			return e.event_log[i].amount
	return -1


#region Damage percents
func test_desperation_applies_at_or_below_its_share_of_max_hp() -> void:
	var p := WitchPassives.new()
	p.low_health_damage_percent = 50
	p.low_health_percent = 50
	var e: CombatEngine = _engine(p, [_hit(1)] as Array[CardData])
	e.witch.health = 21
	var from: int = e.event_log.size()
	e.play_card(0)
	assert_eq(_first_damage(e, from), 4, "above half: nothing")
	e.witch.health = 20
	e.hand = [_hit(1)] as Array[CardData]
	e.end_turn()
	e.hand = [_hit(1)] as Array[CardData]
	from = e.event_log.size()
	e.play_card(0)
	assert_eq(_first_damage(e, from), 6, "at half: +50%")


func test_shellbreaker_needs_block_on_the_target_and_adds_to_desperation() -> void:
	var p := WitchPassives.new()
	p.block_breaker_percent = 25
	p.low_health_damage_percent = 25
	p.low_health_percent = 50
	var e: CombatEngine = _engine(p, [_hit(1, 8)] as Array[CardData])
	assert_eq(e.witch_damage_percent(e.enemies[0]), 0)
	e.enemies[0].block = 2
	assert_eq(e.witch_damage_percent(e.enemies[0]), 25, "block on the target")
	e.witch.health = 10
	assert_eq(e.witch_damage_percent(e.enemies[0]), 50, "both add up into one factor")
	assert_eq(DamageCalc.hit(e, e.witch, e.enemies[0], 8), 12, "8 x 1.5")
	assert_eq(DamageCalc.hit(e, e.witch, e.witch, 8), 8, "never on herself")
	var from: int = e.event_log.size()
	e.play_card(0)
	assert_eq(_first_damage(e, from), 12 - 2, "the hit pays 12; block eats 2 of it")


func test_shellbreaker_does_not_pierce_shield_charges() -> void:
	var p := WitchPassives.new()
	p.block_breaker_percent = 100
	var e: CombatEngine = _engine(p, [_hit(1, 8)] as Array[CardData], [Kit.shielded_enemy(50, 1)] as Array[EnemyData])
	e.enemies[0].block = 5
	e.play_card(0)
	assert_eq(e.enemies[0].health, 50, "the shield charge still absorbs the hit")
	assert_eq(e.enemies[0].shield_charges, 0)


func test_damage_notes_follow_the_live_state() -> void:
	var p := WitchPassives.new()
	p.block_breaker_percent = 25
	p.low_health_damage_percent = 15
	var e: CombatEngine = _engine(p, [] as Array[CardData])
	assert_eq(e.damage_notes().size(), 1, "Shellbreaker always, Desperation only while low")
	e.witch.health = 5
	assert_eq(e.damage_notes().size(), 2)
	var card: CardData = _hit(1)
	var formula: String = card.get_live_formula(e.live_info(card))
	assert_true(formula.contains("15%") and formula.contains("25%"), formula)
	assert_false(formula.contains("x1."), "percentages, never multipliers")
	var shield: CardData = Kit.card(1, [Kit.blk(3)] as Array[CardEffect])
	assert_eq(shield.get_live_formula(e.live_info(shield)), "", "a card with no damage shows no percent note")
#endregion


#region Max Moonlight
func test_the_cap_bonus_raises_room_gains_and_locking_without_touching_the_settings() -> void:
	for bonus: int in [0, 2, 3, 4]:
		var p := WitchPassives.new()
		p.moonlight_cap_bonus = bonus
		var spender: CardData = Kit.card(0, [Kit.spend(3), Kit.paid(Kit.dmg(1))] as Array[CardEffect])
		var e: CombatEngine = _engine(p, [spender] as Array[CardData])
		var base: int = e.settings.moonlight_cap
		var cap: int = base + bonus
		assert_eq(e.moonlight_cap(), cap)
		e.gain_moonlight(cap + 5)
		assert_eq(e.moonlight(), cap, "gains fill the raised cap and stop there")
		var preview: PlayOutcomePreview = e.preview_play_outcome(0)
		e.play_card(0)
		assert_eq(preview.moonlight_after, e.moonlight(), "the drag preview reads the same cap")
		assert_eq(e.moonlight_locked, 3)
		e.gain_moonlight(99)
		assert_eq(e.moonlight() + e.moonlight_locked, cap, "free plus locked fill the raised cap")
		assert_eq(e.moonlight_room(), 0)
		assert_eq(e.clone().moonlight_cap(), cap)
		assert_eq(e.settings.moonlight_cap, base, "the shared settings are never written")


func test_the_cap_bonus_leaves_no_cap_as_no_cap_and_no_passives_as_the_settings() -> void:
	var p := WitchPassives.new()
	p.moonlight_cap_bonus = 2
	var e: CombatEngine = _engine(p, [] as Array[CardData])
	e.settings.moonlight_cap = 0
	assert_eq(e.moonlight_cap(), 0)
	var plain: CombatEngine = _engine(null, [] as Array[CardData])
	assert_eq(plain.moonlight_cap(), plain.settings.moonlight_cap)


func test_the_cap_bonus_by_rank_is_a_base_plus_a_step_and_reaches_the_next_fight() -> void:
	var by_rank: Array[int] = []
	for rank: int in [0, 1, 2, 3]:
		by_rank.append(_mods({&"cap": rank}).to_witch_passives().moonlight_cap_bonus)
	assert_eq(by_rank, [0, 5, 6, 7] as Array[int])
	assert_false(_mods({&"cap": 1}).to_witch_passives().is_empty())
	# A rank changed during a run (debug menu): the fight going on keeps its passives, the next one gets the new ones.
	var run: RunState = RunState.start(null, [] as Array[CardData], 30, 1, _mods({&"cap": 1}))
	var live: WitchPassives = run.witch_passives()
	run.apply_familiar_modifiers(_mods({&"cap": 3}))
	assert_eq(live.moonlight_cap_bonus, 5)
	assert_eq(run.witch_passives().moonlight_cap_bonus, 7)
	run.apply_familiar_modifiers(_mods({}))
	assert_eq(run.witch_passives().moonlight_cap_bonus, 0)
#endregion


#region Blaze
func test_blaze_gives_moonlight_every_player_turn() -> void:
	var p := WitchPassives.new()
	p.turn_moonlight = 2
	var e: CombatEngine = _engine(p, [] as Array[CardData])
	assert_eq(e.moonlight(), 2, "the first turn")
	e.end_turn()
	assert_eq(e.turn, 2)
	assert_eq(e.moonlight(), 2, "last turn's Moonlight expired; this turn's is fresh, not stacked")
#endregion


#region Obi's Paw
func test_paw_makes_the_next_card_free_but_keeps_its_chain_cost() -> void:
	var p := WitchPassives.new()
	p.paw_uses = 2
	var e: CombatEngine = _engine(p, [_hit(1), _hit(2)] as Array[CardData])
	assert_eq(e.paw_charges, 2)
	e.mana = 1
	e.play_card(0)
	assert_eq(e.mana, 0)
	assert_false(e.can_play(0), "a cost-2 card is out of reach with no mana")
	assert_true(e.arm_paw())
	assert_eq(e.paw_charges, 1, "arming takes the use")
	assert_eq(e.live_cost(e.hand[0]), 0, "live_cost honours the armed paw")
	assert_true(e.can_play(0))
	assert_eq(e.preview_play(e.hand[0]), CombatEngine.PlayPreview.EXTEND, "it still links by its chain cost")
	assert_not_null(e.preview_play_outcome(0), "the drag preview runs on the armed clone")
	assert_true(e.play_card(0))
	assert_false(e.paw_armed, "one card only")
	assert_eq(e.mana, 0, "nothing paid")
	assert_eq(e.sequence.entries.size(), 2, "linked as a normal cost-2 card")
	assert_eq(e.sequence.entries[1].cost, 2)
	assert_eq(Kit.count_events(e, CombatEvent.Type.PAW_CHANGED), 2, "armed, then spent")


func test_paw_can_be_taken_back_and_only_on_the_player_turn() -> void:
	var p := WitchPassives.new()
	p.paw_uses = 1
	var e: CombatEngine = _engine(p, [_hit(1)] as Array[CardData])
	assert_true(e.arm_paw())
	assert_false(e.arm_paw(), "already armed")
	assert_true(e.disarm_paw())
	assert_eq(e.paw_charges, 1, "the use came back")
	assert_eq(e.live_cost(e.hand[0]), 1)
	e.end_turn()
	var none: CombatEngine = _engine(null, [_hit(1)] as Array[CardData])
	assert_false(none.arm_paw(), "no star, no paw")


func test_an_armed_paw_survives_the_turn_and_is_lost_with_the_fight() -> void:
	var p := WitchPassives.new()
	p.paw_uses = 1
	var e: CombatEngine = _engine(p, [] as Array[CardData])
	e.arm_paw()
	e.end_turn()
	assert_true(e.paw_armed, "an armed use waits for a card")
	assert_eq(e.paw_charges, 0)


func test_paw_keeps_a_turn_with_unaffordable_cards_open() -> void:
	var p := WitchPassives.new()
	p.paw_uses = 1
	var e: CombatEngine = _engine(p, [_hit(5)] as Array[CardData])
	e.mana = 1
	assert_true(e.has_playable_card(), "a use left: the player may still free the card")
	e.arm_paw()
	assert_true(e.has_playable_card(), "armed: every card is payable")
	e.disarm_paw()
	e.paw_charges = 0
	assert_false(e.has_playable_card())


func test_clone_keeps_the_paw_state() -> void:
	var p := WitchPassives.new()
	p.paw_uses = 2
	var e: CombatEngine = _engine(p, [_hit(1)] as Array[CardData])
	e.arm_paw()
	var copy: CombatEngine = e.clone()
	assert_true(copy.paw_armed)
	assert_eq(copy.paw_charges, 1)
	copy.disarm_paw()
	assert_true(e.paw_armed, "the original is untouched")


func test_paw_leaves_a_moonrise_discount_for_the_next_play() -> void:
	var p := WitchPassives.new()
	p.paw_uses = 1
	var e: CombatEngine = _engine(p, [_hit(2), _hit(2)] as Array[CardData])
	e.set_cost_discount(1)
	e.arm_paw()
	e.play_card(0)
	assert_eq(e.cost_discount, 1, "the paw paid, the discount waits")
	assert_eq(e.live_cost(e.hand[0]), 1)
#endregion


#region Second Wind
func test_second_wind_saves_the_witch_once() -> void:
	var p := WitchPassives.new()
	p.second_wind_percent = 40
	var killer: EnemyData = Kit.enemy(50, [Kit.action([Kit.dmg(999)] as Array[CardEffect])] as Array[EnemyActionData])
	var e: CombatEngine = _engine(p, [] as Array[CardData], [killer] as Array[EnemyData])
	e.end_turn()
	assert_eq(e.outcome, CombatEngine.Outcome.ONGOING, "the lethal hit did not end the fight")
	assert_eq(e.witch.health, 16, "40% of 40")
	assert_true(e.second_wind_used)
	assert_eq(Kit.count_events(e, CombatEvent.Type.SECOND_WIND), 1)
	assert_true(e.make_result().second_wind_used)
	e.end_turn()
	assert_eq(e.outcome, CombatEngine.Outcome.LOST, "only once")


func test_second_wind_rounds_up_and_leaves_at_least_one_hp() -> void:
	var p := WitchPassives.new()
	p.second_wind_percent = 30
	var killer: EnemyData = Kit.enemy(50, [Kit.action([Kit.dmg(999)] as Array[CardEffect])] as Array[EnemyActionData])
	var e: CombatEngine = _engine(p, [] as Array[CardData], [killer] as Array[EnemyData], 33)
	e.witch.max_health = 33
	e.end_turn()
	assert_eq(e.witch.health, 10, "30% of 33 = 9.9, rounded up")
	var tiny := WitchPassives.new()
	tiny.second_wind_percent = 1
	var e2: CombatEngine = _engine(tiny, [] as Array[CardData], [killer] as Array[EnemyData])
	e2.witch.max_health = 10
	e2.end_turn()
	assert_eq(e2.witch.health, 1)


func test_without_the_passive_a_lethal_hit_loses() -> void:
	var killer: EnemyData = Kit.enemy(50, [Kit.action([Kit.dmg(999)] as Array[CardEffect])] as Array[EnemyActionData])
	var e: CombatEngine = _engine(WitchPassives.new(), [] as Array[CardData], [killer] as Array[EnemyData])
	e.end_turn()
	assert_eq(e.outcome, CombatEngine.Outcome.LOST)
	assert_false(e.make_result().second_wind_used)
#endregion


#region Modifiers and the run
func _star(id: StringName, fx: Callable) -> StarData:
	var s := StarData.new()
	s.id = id
	s.max_rank = 3
	fx.call(s)
	return s


func _roster_with(stars: Array[StarData]) -> FamiliarRoster:
	var chart := StarChartData.new()
	chart.root_star = &"root"
	chart.stars = stars
	var familiar := FamiliarData.new()
	familiar.id = &"fam"
	familiar.revealed = true
	familiar.star_chart = chart
	var roster := FamiliarRoster.new()
	roster.familiars = [familiar] as Array[FamiliarData]
	return roster


func _mods(ranks: Dictionary) -> FamiliarModifiers:
	var stars: Array[StarData] = [
		_star(&"root", func(s: StarData) -> void: s.max_rank = 1),
		_star(&"bones", func(s: StarData) -> void: s.bones_per_enemy = 1),
		_star(&"basket", func(s: StarData) -> void: s.gather_bonus = 1),
		_star(&"eye", func(s: StarData) -> void: s.rerolls = 1),
		_star(&"wind", func(s: StarData) -> void:
			s.second_wind_percent = 30
			s.second_wind_percent_per_rank = 10),
		_star(&"desp", func(s: StarData) -> void:
			s.low_health_damage_percent = 15
			s.low_health_percent = 40),
		_star(&"shell", func(s: StarData) -> void: s.block_breaker_percent = 25),
		_star(&"paw", func(s: StarData) -> void: s.paw_uses = 1),
		_star(&"cap", func(s: StarData) -> void:
			s.moonlight_cap_bonus = 5
			s.moonlight_cap_bonus_per_rank = 1),
		_star(&"blaze", func(s: StarData) -> void: s.turn_moonlight = 1),
	]
	return FamiliarModifiers.from_ranks(_roster_with(stars), {&"fam": ranks})


func test_modifiers_sum_the_new_effects_per_rank() -> void:
	var m: FamiliarModifiers = _mods({&"bones": 2, &"basket": 3, &"eye": 1, &"desp": 3, &"shell": 2, &"paw": 3, &"blaze": 2})
	assert_eq(m.bones_per_enemy, 2)
	assert_eq(m.gather_bonus, 3)
	assert_eq(m.rerolls, 1)
	assert_eq(m.low_health_damage_percent, 45)
	assert_eq(m.low_health_percent, 40)
	assert_eq(m.block_breaker_percent, 50)
	assert_eq(m.paw_uses, 3)
	assert_eq(m.turn_moonlight, 2)
	var p: WitchPassives = m.to_witch_passives()
	assert_eq(p.paw_uses, 3)
	assert_eq(p.block_breaker_percent, 50)
	assert_eq(p.turn_moonlight, 2)
	assert_false(p.is_empty())
	assert_true(WitchPassives.new().is_empty())


func test_second_wind_percent_grows_by_rank_and_is_left_out_once_spent() -> void:
	var by_rank: Array[int] = []
	for rank: int in [1, 2, 3]:
		by_rank.append(_mods({&"wind": rank}).second_wind_percent)
	assert_eq(by_rank, [30, 40, 50] as Array[int])
	var m: FamiliarModifiers = _mods({&"wind": 2})
	assert_eq(m.to_witch_passives().second_wind_percent, 40)
	assert_eq(m.to_witch_passives(true).second_wind_percent, 0, "already used this run")
	assert_eq(_mods({}).second_wind_percent, 0)


func test_run_spends_second_wind_once_and_passes_it_on() -> void:
	var run: RunState = RunState.start(null, [] as Array[CardData], 30, 1, _mods({&"wind": 1}))
	assert_eq(run.witch_passives().second_wind_percent, 30)
	run.spend_second_wind()
	assert_eq(run.witch_passives().second_wind_percent, 0)


func test_keen_eye_rerolls_are_shared_and_run_out() -> void:
	var run: RunState = RunState.start(null, [] as Array[CardData], 30, 1, _mods({&"eye": 2}))
	assert_true(run.has_rerolls())
	assert_eq(run.rerolls_left(), 2)
	assert_true(run.use_reroll())
	assert_true(run.use_reroll())
	assert_false(run.use_reroll(), "none left")
	assert_eq(run.rerolls_left(), 0)
	var plain: RunState = RunState.start(null, [] as Array[CardData], 30, 1)
	assert_false(plain.has_rerolls())
	assert_false(plain.use_reroll())


func test_shop_reroll_redraws_the_stock_and_spends_a_shared_reroll() -> void:
	var run: RunState = RunState.start(null, [] as Array[CardData], 30, 5, _mods({&"eye": 1}))
	var pool: RewardPool = DungeonTestSupport.make_pool(8, 4, 3)
	var shop_settings := ShopSettings.new()
	shop_settings.stock_size = 4
	var session := ShopSession.new(run, shop_settings, pool, &"shop")
	assert_true(session.can_reroll())
	assert_true(session.reroll())
	assert_eq(session.get_stock().size(), 4)
	assert_eq(run.rerolls_left(), 0)
	assert_false(session.reroll(), "the one reroll is spent")
	var plain: RunState = RunState.start(null, [] as Array[CardData], 30, 5)
	assert_false(ShopSession.new(plain, shop_settings, pool, &"shop").reroll())


func test_lucky_basket_adds_to_the_first_ingredient_only() -> void:
	var run: RunState = RunState.start(null, [] as Array[CardData], 30, 1, _mods({&"basket": 2}))
	var bundle: Dictionary[StringName, int] = {&"ghostwheat": 2, &"candle": 1}
	var more: Dictionary[StringName, int] = run.with_gather_bonus(bundle)
	assert_eq(more[&"ghostwheat"], 4)
	assert_eq(more[&"candle"], 1)
	assert_eq(bundle[&"ghostwheat"], 2, "the original bundle is untouched")
	var none: RunState = RunState.start(null, [] as Array[CardData], 30, 1)
	assert_eq(none.with_gather_bonus(bundle), bundle)
	assert_true(run.with_gather_bonus({} as Dictionary[StringName, int]).is_empty(), "nothing gathered, nothing added")


func test_bone_hoard_counts_encounter_enemies_only() -> void:
	var enc := EncounterData.new()
	enc.enemies = [EnemyData.new(), EnemyData.new()] as Array[EnemyData]
	assert_eq(RunState.bones_for_encounter(enc, 3, 2), 10, "(3 + 2) x 2 enemies; spawned ones are not in the encounter")
	assert_eq(RunState.bones_for_encounter(enc, 3), 6)
	var run: RunState = RunState.start(null, [] as Array[CardData], 30, 1, _mods({&"bones": 3}))
	assert_eq(run.bones_per_enemy_bonus(), 3)


func test_effect_text_gives_percentages_and_each_rank() -> void:
	var s := StarData.new()
	s.low_health_damage_percent = 15
	s.low_health_percent = 50
	assert_eq(s.effect_text(2), "+30% damage at or below 50% HP")
	var wind := StarData.new()
	wind.second_wind_percent = 30
	wind.second_wind_percent_per_rank = 10
	assert_eq(wind.effect_text(1), "Once per run, a lethal hit leaves you at 30% HP")
	assert_eq(wind.effect_text(3), "Once per run, a lethal hit leaves you at 50% HP")
	var cap := StarData.new()
	cap.moonlight_cap_bonus = 5
	cap.moonlight_cap_bonus_per_rank = 1
	assert_eq(cap.effect_text(1), "+5 max Moonlight")
	assert_eq(cap.effect_text(3), "+7 max Moonlight")
	var shell := StarData.new()
	shell.block_breaker_percent = 25
	assert_eq(shell.effect_text(1), "+25% damage to enemies with Block")
#endregion
