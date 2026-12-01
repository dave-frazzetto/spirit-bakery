extends GutTest
## Effect library, targeting, Sugar, block, heal, draw, statuses (SDD 7.5, 7.6, 11.1).

const K = preload("res://tests/support/combat_test_kit.gd")
const R = Targeting.Rule


func _three() -> Array[EnemyData]:
	return [K.enemy(20, [], "A"), K.enemy(20, [], "B"), K.enemy(20, [], "C")]


func test_default_target_is_front_enemy() -> void:
	var e: CombatEngine = K.engine(_three(), [K.card(0, [K.dmg(5)])])
	e.play_card(0)
	assert_eq([e.enemies[0].health, e.enemies[1].health, e.enemies[2].health], [15, 20, 20])


func test_back_and_second_and_all_targeting() -> void:
	var back: CardData = K.card(0, [K.dmg(3, R.OPPONENT_BACK)])
	var e: CombatEngine = K.engine(_three(), [back])
	e.play_card(0)
	assert_eq(e.enemies[2].health, 17)
	var two: CardData = K.card(1, [K.dmg(9, R.OPPONENT_FRONT), K.dmg(5, R.OPPONENT_SECOND)])
	e = K.engine(_three(), [two])
	e.mana = 1
	e.play_card(0)
	assert_eq([e.enemies[0].health, e.enemies[1].health, e.enemies[2].health], [11, 15, 20])
	var all: CardData = K.card(0, [K.dmg(4, R.OPPONENT_ALL)])
	e = K.engine(_three(), [all])
	e.play_card(0)
	assert_eq([e.enemies[0].health, e.enemies[1].health, e.enemies[2].health], [16, 16, 16])


func test_behind_front_targeting_skips_the_front_enemy() -> void:
	var card: CardData = K.card(0, [K.dmg(3, R.OPPONENT_BEHIND_FRONT)])
	var e: CombatEngine = K.engine(_three(), [card])
	e.play_card(0)
	assert_eq([e.enemies[0].health, e.enemies[1].health, e.enemies[2].health], [20, 17, 17])
	e = K.engine([K.enemy(50)], [card])
	e.play_card(0)
	assert_eq(e.enemies[0].health, 50, "a lone enemy is the front one: nothing is hit")


func test_second_target_with_one_enemy_hits_the_front_one() -> void:
	var two: CardData = K.card(0, [K.dmg(9, R.OPPONENT_FRONT), K.dmg(5, R.OPPONENT_SECOND)])
	var e: CombatEngine = K.engine([K.enemy(50)], [two])
	e.play_card(0)
	assert_eq(e.enemies[0].health, 36, "documented fallback: SECOND hits the only enemy")


func test_enemies_shift_forward_after_a_death_and_back_targets_last() -> void:
	var kill: CardData = K.card(0, [K.dmg(20)])
	var e: CombatEngine = K.engine(_three(), [kill, K.card(1, [K.dmg(3)]), K.card(2, [K.dmg(3, R.OPPONENT_BACK)])])
	e.mana = 3
	e.play_card(0)
	assert_eq(e.enemies.size(), 2)
	assert_eq(e.enemies[0].display_name, "B", "B shifted to the front")
	assert_eq(e.fallen[0].display_name, "A")
	e.play_card(0)
	assert_eq(e.enemies.size(), 1, "the replayed 20-damage card killed B (the new front); the 3-damage card then hit C, now in front")
	assert_eq(e.enemies[0].display_name, "C")
	assert_eq(e.enemies[0].health, 17)


func test_position_targeting_retargets_on_replay() -> void:
	# kill card replays and hits whoever is in front now.
	var kill: CardData = K.card(0, [K.dmg(20)])
	var small: CardData = K.card(1, [K.dmg(1)])
	var e: CombatEngine = K.engine(_three(), [kill, small])
	e.mana = 1
	e.play_card(0)
	assert_eq(e.enemies.size(), 2)
	e.play_card(0)
	assert_eq(e.enemies.size(), 1, "replayed kill card killed the new front enemy, then 1 dmg to the next")
	assert_eq(e.enemies[0].health, 19)


func test_block_absorbs_damage() -> void:
	var foe: EnemyData = K.enemy(30, [K.action([K.dmg(5)])])
	var e: CombatEngine = K.engine([foe], [K.card(0, [K.blk(3)])])
	e.play_card(0)
	assert_eq(e.witch.block, 3)
	e.end_turn()
	assert_eq(e.witch.health, 38, "5 damage minus 3 block")


func test_witch_block_clears_at_start_of_player_turn_not_before() -> void:
	var foe: EnemyData = K.enemy(30, [K.action([K.dmg(1)])])
	var e: CombatEngine = K.engine([foe], [K.card(0, [K.blk(6)])])
	e.play_card(0)
	e.end_turn()
	assert_eq(e.turn, 2)
	assert_eq(e.witch.block, 0, "cleared when the new player turn started")
	assert_eq(e.witch.health, 40, "block survived the enemy turn and absorbed the hit")


func test_enemy_block_clears_at_start_of_its_own_turn() -> void:
	var foe: EnemyData = K.enemy(30, [K.action([K.blk(8)], R.SELF), K.action([K.dmg(1)])])
	var e: CombatEngine = K.engine([foe], [K.card(0, [K.dmg(5)])])
	e.end_turn()
	assert_eq(e.enemies[0].block, 8)
	assert_eq(e.turn, 2)
	assert_eq(e.enemies[0].block, 8, "still there during the player's turn")
	e.hand = [K.card(0, [K.dmg(5)])]
	e.play_card(0)
	assert_eq(e.enemies[0].health, 30, "block ate the damage")
	e.end_turn()
	assert_eq(e.enemies[0].block, 0, "cleared at the start of its next turn")


func test_heal_never_exceeds_max() -> void:
	var e: CombatEngine = K.engine([K.enemy(30)], [K.card(0, [K.heal(10)])], [], [], null, 37)
	e.play_card(0)
	assert_eq(e.witch.health, 40)


func test_heal_most_damaged_ally_for_enemies() -> void:
	var healer: EnemyData = K.enemy(20, [K.action([K.heal(6, R.ALLY_MOST_DAMAGED)], R.ALLY_MOST_DAMAGED)], "Healer")
	var e: CombatEngine = K.engine([K.enemy(20, [], "Front"), healer])
	e.enemies[0].health = 5
	e.enemies[1].health = 15
	e.end_turn()
	assert_eq(e.enemies[0].health, 11)
	assert_eq(e.enemies[1].health, 15)


# Sugar -------------------------------------------------------------------------------------------

func test_gain_sugar_and_replay_gains_every_time() -> void:
	var gain: CardData = K.card(0, [K.sugar(1)])
	var next: CardData = K.card(1, [K.dmg(1)])
	var e: CombatEngine = K.engine([K.enemy(50)], [gain, next])
	e.mana = 1
	e.play_card(0)
	assert_eq(e.witch.sugar, 1)
	e.play_card(0)
	assert_eq(e.witch.sugar, 2, "the replayed gain card added Sugar again")


func test_optional_sugar_spend_with_sugar() -> void:
	var rush: CardData = K.card(0, [K.sugar_dmg(4, 1, 6)])
	var e: CombatEngine = K.engine([K.enemy(50)], [rush])
	e.witch.sugar = 3
	e.play_card(0)
	assert_eq(e.enemies[0].health, 40, "4 + 6")
	assert_eq(e.witch.sugar, 2)


func test_optional_sugar_without_sugar_still_deals_base() -> void:
	var rush: CardData = K.card(0, [K.sugar_dmg(4, 1, 6)])
	var e: CombatEngine = K.engine([K.enemy(50)], [rush])
	e.play_card(0)
	assert_eq(e.enemies[0].health, 46)
	assert_eq(e.witch.sugar, 0)


func test_required_sugar_fails_whole_effect_without_sugar() -> void:
	var rush: CardData = K.card(0, [K.sugar_dmg(4, 1, 6, true)])
	var e: CombatEngine = K.engine([K.enemy(50)], [rush])
	e.play_card(0)
	assert_eq(e.enemies[0].health, 50, "nothing dealt")
	assert_eq(K.count_events(e, CombatEvent.Type.EFFECT_FAILED), 1)


func test_required_sugar_works_with_sugar() -> void:
	var rush: CardData = K.card(0, [K.sugar_dmg(4, 2, 5, true)])
	var e: CombatEngine = K.engine([K.enemy(50)], [rush])
	e.witch.sugar = 2
	e.play_card(0)
	assert_eq(e.enemies[0].health, 36, "4 + 2*5")
	assert_eq(e.witch.sugar, 0)


func test_required_sugar_needs_the_full_amount() -> void:
	var rush: CardData = K.card(0, [K.sugar_dmg(4, 2, 5, true)])
	var e: CombatEngine = K.engine([K.enemy(50)], [rush])
	e.witch.sugar = 1
	e.play_card(0)
	assert_eq(e.enemies[0].health, 50)
	assert_eq(e.witch.sugar, 1, "failed effect spends nothing")


func test_spend_all_sugar() -> void:
	var feast: CardData = K.card(0, [K.sugar_dmg(6, -1, 4)])
	var e: CombatEngine = K.engine([K.enemy(100)], [feast])
	e.witch.sugar = 3
	e.play_card(0)
	assert_eq(e.enemies[0].health, 100 - 6 - 12)
	assert_eq(e.witch.sugar, 0)


func test_multi_target_sugar_spent_once_bonus_to_every_target() -> void:
	var storm: CardData = K.card(0, [K.sugar(3), K.sugar_dmg(4, -1, 4, false, R.OPPONENT_ALL)])
	var e: CombatEngine = K.engine(_three(), [storm])
	e.play_card(0)
	assert_eq(e.witch.sugar, 0, "gained 3 then spent all, once")
	for foe: Combatant in e.enemies:
		assert_eq(foe.health, 20 - 4 - 12)
	assert_eq(K.count_events(e, CombatEvent.Type.SUGAR_SPENT), 1)


# Draw ---------------------------------------------------------------------------------------------

func test_draw_effect_draws_from_pile() -> void:
	var a: CardData = K.card(1, [])
	var e: CombatEngine = K.engine([K.enemy(50)], [K.card(0, [K.draw(2)])], [a, K.card(2, []), K.card(3, [])])
	e.play_card(0)
	assert_eq(e.hand.size(), 2)
	assert_eq(e.draw_pile.size(), 1)


func test_draw_reshuffles_discard_mid_draw() -> void:
	var d1: CardData = K.card(1, [], R.OPPONENT_FRONT, "d1")
	var x1: CardData = K.card(2, [], R.OPPONENT_FRONT, "x1")
	var x2: CardData = K.card(3, [], R.OPPONENT_FRONT, "x2")
	var e: CombatEngine = K.engine([K.enemy(50)], [K.card(0, [K.draw(3)])], [d1], [x1, x2])
	e.play_card(0)
	assert_eq(e.hand.size(), 3, "1 from the pile, then reshuffled discard supplied 2 (the played card is in discard too)")
	assert_eq(K.count_events(e, CombatEvent.Type.PILE_RESHUFFLED), 1)


func test_draw_with_both_piles_empty_draws_fewer() -> void:
	var e: CombatEngine = K.engine([K.enemy(50)], [K.card(0, [K.draw(3)])], [K.card(1, [])])
	e.play_card(0)
	assert_eq(e.hand.size() + e.draw_pile.size() + e.discard_pile.size(), 2)
	assert_gte(e.hand.size(), 1)


func test_no_cards_at_all_draw_nothing_and_do_not_error() -> void:
	var e: CombatEngine = K.engine([K.enemy(50)], [])
	e.draw_cards(5)
	assert_eq(e.hand.size(), 0)


func test_draw_cap_limits_effect_draws_per_turn() -> void:
	var s := CombatSettings.new()
	s.max_effect_draws_per_turn = 2
	var pile: Array[CardData] = []
	for i: int in 10:
		pile.append(K.card(1, []))
	var e: CombatEngine = K.engine([K.enemy(50)], [K.card(0, [K.draw(5)])], pile, [], s)
	e.play_card(0)
	assert_eq(e.hand.size(), 2)
	assert_eq(K.count_events(e, CombatEvent.Type.DRAW_CAPPED), 1)


func test_replayed_draw_chain_is_capped() -> void:
	var s := CombatSettings.new()
	s.max_effect_draws_per_turn = 3
	var pile: Array[CardData] = []
	for i: int in 20:
		pile.append(K.card(0, []))
	var hand: Array[CardData] = [K.card(0, [K.draw(1)]), K.card(1, [K.draw(1)]), K.card(2, [K.draw(1)]), K.card(3, [K.draw(1)])]
	var e: CombatEngine = K.engine([K.enemy(50)], hand, pile, [], s)
	e.mana = 6
	for i: int in 4:
		e.play_card(0)
	assert_eq(e.hand.size(), 3, "1+2+3+4 draws requested, only 3 allowed")


# Statuses -----------------------------------------------------------------------------------------

func test_status_modifies_damage_through_hooks() -> void:
	var foe: EnemyData = K.enemy(30, [K.action([K.status_fx(2, 1, R.ALLY_ALL)], R.ALLY_ALL), K.action([K.dmg(4)])])
	var e: CombatEngine = K.engine([foe])
	e.end_turn()
	assert_eq(e.enemies[0].statuses.size(), 1)
	assert_eq(e.enemies[0].statuses[0].duration, 1, "visible counter")
	assert_eq(e.intent_damage(e.enemies[0]), 6, "Slam intent shows the buffed damage")


func test_status_counter_ticks_down_and_expires_at_owner_turn_start() -> void:
	var foe: EnemyData = K.enemy(30, [K.action([K.status_fx(2, 3, R.ALLY_ALL)], R.ALLY_ALL), K.action([]), K.action([]), K.action([])])
	var e: CombatEngine = K.engine([foe])
	e.end_turn()
	var status: StatusEffect = e.enemies[0].statuses[0]
	assert_eq(status.duration, 3)
	e.end_turn()
	assert_eq(status.duration, 2, "ticked at the start of the enemy's turn")
	e.end_turn()
	assert_eq(status.duration, 1)
	e.end_turn()
	assert_eq(e.enemies[0].statuses.size(), 0, "expired")
	assert_eq(K.count_events(e, CombatEvent.Type.STATUS_EXPIRED), 1)


func test_rally_for_two_turns_buffs_the_next_enemy_attacks_then_expires() -> void:
	var rally: EnemyActionData = K.action([K.status_fx(2, 2, R.ALLY_ALL)], R.ALLY_ALL)
	var slam: EnemyActionData = K.action([K.dmg(4)])
	var brute: EnemyData = K.enemy(30, [slam], "Brute")
	var shield: EnemyActionData = K.action([K.blk(1)], R.SELF)
	var moth: EnemyData = K.enemy(30, [rally, shield], "Moth")
	var e: CombatEngine = K.engine([brute, moth], [K.card(0, [K.dmg(1)])])
	e.end_turn()
	assert_eq(e.witch.health, 36, "brute slams, then the moth rallies")
	assert_eq(e.enemies[0].statuses.size(), 1, "rally applied")
	e.play_card(0)
	assert_eq(e.witch.health, 36, "enemy actions never replay on the player's turn")
	e.end_turn()
	assert_eq(e.witch.health, 36 - 6, "the brute's next slam deals 4 + 2 while rallied")
	e.end_turn()
	assert_eq(e.witch.health, 30 - 4, "rally wore off at the start of the brute's turn after that")


func test_witch_status_ticks_at_player_turn_start() -> void:
	var e: CombatEngine = K.engine([K.enemy(50)], [K.card(0, [K.status_fx(1, 2, R.SELF)])])
	e.play_card(0)
	assert_eq(e.witch.statuses[0].duration, 2)
	e.end_turn()
	assert_eq(e.witch.statuses[0].duration, 1)


func test_reapplying_status_refreshes_instead_of_stacking() -> void:
	var up: CardData = K.card(0, [K.status_fx(2, 2, R.SELF)])
	var e: CombatEngine = K.engine([K.enemy(50)], [up])
	e.play_card(0)
	e.hand = [K.card(1, [K.status_fx(2, 2, R.SELF)])]
	e.mana = 1
	e.play_card(0)
	assert_eq(e.witch.statuses.size(), 1)


func test_shared_status_template_is_not_mutated() -> void:
	var fx: ApplyStatusEffect = K.status_fx(2, 2, R.SELF)
	var e: CombatEngine = K.engine([K.enemy(50)], [K.card(0, [fx])])
	e.play_card(0)
	e.end_turn()
	assert_eq(fx.status.duration, 2, "template untouched")


func test_encounter_start_effects_resolve_once_at_fight_start() -> void:
	var enc := EncounterData.new()
	enc.enemies = [K.enemy(20), K.enemy(20)]
	enc.start_effects = [K.blk(5, R.ALLY_ALL)]
	var e := CombatEngine.new()
	var empty: Array[CardData] = []
	var settings := CombatSettings.new()
	settings.auto_end_turn = false
	e.setup(enc, empty, 40, 40, 1, settings)
	e.start()
	assert_eq(e.enemies[0].block, 5)
	assert_eq(e.enemies[1].block, 5)


func test_effect_describe_texts() -> void:
	assert_eq(K.dmg(5).describe(), "Deal 5 damage")
	assert_eq(K.dmg(7, R.OPPONENT_BACK).describe(), "Deal 7 damage to the back enemy")
	assert_eq(K.sugar_dmg(4, 1, 6).describe(), "Deal 4 damage; spend 1 Sugar for +6")
	assert_eq(K.sugar_dmg(6, -1, 4).describe(), "Deal 6 damage; spend all Sugar for +4 each")
	assert_eq(K.blk(4).describe(), "Gain 4 block")
	assert_eq(K.heal(2).describe(), "Heal 2")
	assert_eq(K.draw(1).describe(), "Draw 1 card")
	assert_eq(K.draw(2).describe(), "Draw 2 cards")
	assert_eq(K.sugar(2).describe(), "Gain 2 Sugar")
