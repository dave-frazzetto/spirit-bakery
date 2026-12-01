extends GutTest
## Effect library, targeting, Sugar, block, heal, draw, statuses: one broad test per rule, so a redesign of a rule means
## editing one test. Numbers come from the fixtures (combat_test_kit.gd) and each test's own CombatSettings.

const K = preload("res://tests/support/combat_test_kit.gd")
const R = Targeting.Rule


func _three() -> Array[EnemyData]:
	return [K.enemy(20, [], "A"), K.enemy(20, [], "B"), K.enemy(20, [], "C")]


func _healths(e: CombatEngine) -> Array[int]:
	var out: Array[int] = []
	for foe: Combatant in e.enemies:
		out.append(foe.health)
	return out


## Engine against [param foes] that plays the single card with [param effects] (cost 0); returns the engine.
func _play(foes: Array[EnemyData], effects: Array[CardEffect], sugar: int = 0) -> CombatEngine:
	var e: CombatEngine = K.engine(foes, [K.card(0, effects)])
	e.witch.sugar = sugar
	e.play_card(0)
	return e


func _pile(n: int, cost: int) -> Array[CardData]:
	var out: Array[CardData] = []
	for i: int in n:
		out.append(K.card(cost, []))
	return out


## Rule: targets are picked by position: front by default, back, second, all, behind the front; with one enemy SECOND
## falls back to the front one and BEHIND_FRONT hits nothing.
func test_targeting_picks_enemies_by_position() -> void:
	assert_eq(_healths(_play(_three(), [K.dmg(5)])), [15, 20, 20] as Array[int], "default: front")
	assert_eq(_healths(_play(_three(), [K.dmg(3, R.OPPONENT_BACK)])), [20, 20, 17] as Array[int], "back")
	assert_eq(_healths(_play(_three(), [K.dmg(9, R.OPPONENT_FRONT), K.dmg(5, R.OPPONENT_SECOND)])), [11, 15, 20] as Array[int], "second")
	assert_eq(_healths(_play(_three(), [K.dmg(4, R.OPPONENT_ALL)])), [16, 16, 16] as Array[int], "all")
	assert_eq(_healths(_play(_three(), [K.dmg(3, R.OPPONENT_BEHIND_FRONT)])), [20, 17, 17] as Array[int], "behind the front")
	assert_eq(_healths(_play([K.enemy(50)], [K.dmg(9, R.OPPONENT_FRONT), K.dmg(5, R.OPPONENT_SECOND)])), [36] as Array[int], "SECOND with one enemy hits it")
	assert_eq(_healths(_play([K.enemy(50)], [K.dmg(3, R.OPPONENT_BEHIND_FRONT)])), [50] as Array[int], "a lone enemy is the front one")


## Rule: after a death the enemies shift forward, and positional targets are picked again on every replay.
func test_targets_shift_after_deaths_and_retarget_on_replay() -> void:
	var e: CombatEngine = K.engine(_three(), [K.card(0, [K.dmg(20)]), K.card(1, [K.dmg(3)]), K.card(2, [K.dmg(3, R.OPPONENT_BACK)])])
	e.mana = 3
	e.play_card(0)
	assert_eq(e.enemies.size(), 2)
	assert_eq(e.enemies[0].display_name, "B", "B shifted to the front")
	assert_eq(e.fallen[0].display_name, "A")
	e.play_card(0)
	assert_eq(e.enemies.size(), 1, "the replayed 20-damage card killed B, the new front")
	assert_eq(e.enemies[0].display_name, "C")
	assert_eq(e.enemies[0].health, 17, "the new card hit C, now in front")
	e.play_card(0)
	assert_eq(e.outcome, CombatEngine.Outcome.WON, "the replay's 20 hit C, the last one standing")


## Rule: block absorbs damage; the witch's block lasts through the enemy turn and clears when her turn starts, an
## enemy's block lasts through the player turn and clears when its own turn starts.
func test_block() -> void:
	var foe: EnemyData = K.enemy(30, [K.action([K.dmg(5)])])
	var e: CombatEngine = K.engine([foe], [K.card(0, [K.blk(3)])])
	var health: int = e.witch.health
	e.play_card(0)
	assert_eq(e.witch.block, 3)
	e.end_turn()
	assert_eq(e.witch.health, health - (5 - 3), "5 damage minus 3 block")
	assert_eq(e.witch.block, 0, "cleared when the new player turn started")
	foe = K.enemy(30, [K.action([K.blk(8)], R.SELF), K.action([K.dmg(1)])])
	e = K.engine([foe])
	e.end_turn()
	assert_eq(e.enemies[0].block, 8, "still there during the player's turn")
	e.hand = [K.card(0, [K.dmg(5)])]
	e.play_card(0)
	assert_eq(e.enemies[0].health, 30, "block ate the damage")
	e.end_turn()
	assert_eq(e.enemies[0].block, 0, "cleared at the start of its next turn")


## Rule: healing never exceeds max health; an enemy healer heals the most damaged ally.
func test_heal() -> void:
	var e: CombatEngine = K.engine([K.enemy(30)], [K.card(0, [K.heal(10)])], [], [], null, 37)
	e.play_card(0)
	assert_eq(e.witch.health, e.witch.max_health)
	var healer: EnemyData = K.enemy(20, [K.action([K.heal(6, R.ALLY_MOST_DAMAGED)], R.ALLY_MOST_DAMAGED)], "Healer")
	e = K.engine([K.enemy(20, [], "Front"), healer])
	e.enemies[0].health = 5
	e.enemies[1].health = 15
	e.end_turn()
	assert_eq(_healths(e), [11, 15] as Array[int])


## Rule: Sugar is gained by effects (again on every replay); an optional spend adds its bonus when there is Sugar and
## deals the base damage when there is none.
func test_sugar_gain_and_optional_spend() -> void:
	var e: CombatEngine = K.engine([K.enemy(50)], [K.card(0, [K.sugar(1)]), K.card(1, [K.dmg(1)])])
	e.mana = 1
	e.play_card(0)
	assert_eq(e.witch.sugar, 1)
	e.play_card(0)
	assert_eq(e.witch.sugar, 2, "the replayed gain card added Sugar again")
	e = _play([K.enemy(50)], [K.sugar_dmg(4, 1, 6)], 3)
	assert_eq(e.enemies[0].health, 50 - (4 + 6))
	assert_eq(e.witch.sugar, 2)
	e = _play([K.enemy(50)], [K.sugar_dmg(4, 1, 6)])
	assert_eq(e.enemies[0].health, 50 - 4, "no Sugar: base damage")
	assert_eq(e.witch.sugar, 0)


## Rule: a required Sugar spend fails the whole effect (spending nothing) unless the full amount is there; "all" spends
## every Sugar; a multi-target effect spends once and gives the bonus to every target.
func test_sugar_required_and_spend_all() -> void:
	var e: CombatEngine = _play([K.enemy(50)], [K.sugar_dmg(4, 1, 6, true)])
	assert_eq(e.enemies[0].health, 50, "nothing dealt")
	assert_eq(K.count_events(e, CombatEvent.Type.EFFECT_FAILED), 1)
	e = _play([K.enemy(50)], [K.sugar_dmg(4, 2, 5, true)], 1)
	assert_eq(e.enemies[0].health, 50, "needs the full amount")
	assert_eq(e.witch.sugar, 1, "a failed effect spends nothing")
	e = _play([K.enemy(50)], [K.sugar_dmg(4, 2, 5, true)], 2)
	assert_eq(e.enemies[0].health, 50 - (4 + 2 * 5))
	assert_eq(e.witch.sugar, 0)
	e = _play([K.enemy(100)], [K.sugar_dmg(6, -1, 4)], 3)
	assert_eq(e.enemies[0].health, 100 - 6 - 3 * 4, "spend all")
	assert_eq(e.witch.sugar, 0)
	e = _play(_three(), [K.sugar(3), K.sugar_dmg(4, -1, 4, false, R.OPPONENT_ALL)])
	assert_eq(e.witch.sugar, 0, "gained 3 then spent all, once")
	assert_eq(_healths(e), [20 - 4 - 12, 20 - 4 - 12, 20 - 4 - 12] as Array[int])
	assert_eq(K.count_events(e, CombatEvent.Type.SUGAR_SPENT), 1)


## Rule: draw effects take cards from the pile, reshuffle the discard mid draw, and draw fewer (or nothing) without error
## when both piles run out.
func test_draw() -> void:
	var e: CombatEngine = K.engine([K.enemy(50)], [K.card(0, [K.draw(2)])], _pile(3, 1))
	e.play_card(0)
	assert_eq(e.hand.size(), 2)
	assert_eq(e.draw_pile.size(), 1)
	e = K.engine([K.enemy(50)], [K.card(0, [K.draw(3)])], _pile(1, 1), _pile(2, 2))
	e.play_card(0)
	assert_eq(e.hand.size(), 3, "1 from the pile, then the reshuffled discard")
	assert_eq(K.count_events(e, CombatEvent.Type.PILE_RESHUFFLED), 1)
	e = K.engine([K.enemy(50)], [K.card(0, [K.draw(3)])], _pile(1, 1))
	e.play_card(0)
	assert_eq(e.hand.size() + e.draw_pile.size() + e.discard_pile.size(), 2, "no card made up")
	assert_gte(e.hand.size(), 1)
	e = K.engine([K.enemy(50)], [])
	e.draw_cards(5)
	assert_eq(e.hand.size(), 0, "no cards at all: draws nothing")


## Rule: effect draws are capped per turn by max_effect_draws_per_turn, also along a replayed draw chain.
func test_draw_cap() -> void:
	var s := CombatSettings.new()
	s.max_effect_draws_per_turn = 2
	var e: CombatEngine = K.engine([K.enemy(50)], [K.card(0, [K.draw(5)])], _pile(10, 1), [], s)
	e.play_card(0)
	assert_eq(e.hand.size(), s.max_effect_draws_per_turn)
	assert_eq(K.count_events(e, CombatEvent.Type.DRAW_CAPPED), 1)
	s.max_effect_draws_per_turn = 3
	var hand: Array[CardData] = [K.card(0, [K.draw(1)]), K.card(1, [K.draw(1)]), K.card(2, [K.draw(1)]), K.card(3, [K.draw(1)])]
	e = K.engine([K.enemy(50)], hand, _pile(20, 0), [], s)
	e.mana = 6
	for i: int in 4:
		e.play_card(0)
	assert_eq(e.hand.size(), s.max_effect_draws_per_turn, "1+2+3+4 draws requested")


## Rule: statuses modify damage through hooks (intents show it); their counters tick at the start of the owner's turn
## (the witch's at the player turn start) and expire at zero; a rally buffs the next attacks then wears off;
## reapplying refreshes instead of stacking.
func test_statuses() -> void:
	var foe: EnemyData = K.enemy(30, [K.action([K.status_fx(2, 3, R.ALLY_ALL)], R.ALLY_ALL), K.action([K.dmg(4)]), K.action([]), K.action([])])
	var e: CombatEngine = K.engine([foe])
	e.end_turn()
	var status: StatusEffect = e.enemies[0].statuses[0]
	assert_eq(status.duration, 3, "visible counter")
	assert_eq(e.intent_damage(e.enemies[0]), 4 + 2, "the intent shows the buffed damage")
	e.end_turn()
	assert_eq(status.duration, 2, "ticked at the start of the enemy's turn")
	e.end_turn()
	e.end_turn()
	assert_eq(e.enemies[0].statuses.size(), 0, "expired")
	assert_eq(K.count_events(e, CombatEvent.Type.STATUS_EXPIRED), 1)
	# Rally: the brute's next slams deal more while it lasts.
	var rally: EnemyActionData = K.action([K.status_fx(2, 2, R.ALLY_ALL)], R.ALLY_ALL)
	var brute: EnemyData = K.enemy(30, [K.action([K.dmg(4)])], "Brute")
	var moth: EnemyData = K.enemy(30, [rally, K.action([K.blk(1)], R.SELF)], "Moth")
	e = K.engine([brute, moth], [K.card(0, [K.dmg(1)])])
	var health: int = e.witch.health
	e.end_turn()
	assert_eq(e.witch.health, health - 4, "brute slams, then the moth rallies")
	e.play_card(0)
	e.end_turn()
	assert_eq(e.witch.health, health - 4 - (4 + 2), "rallied slam")
	e.end_turn()
	assert_eq(e.witch.health, health - 10 - 4, "rally wore off at the start of the brute's turn after that")
	# The witch's own status ticks at the player turn start; reapplying refreshes.
	e = K.engine([K.enemy(50)], [K.card(0, [K.status_fx(1, 2, R.SELF)])])
	e.play_card(0)
	assert_eq(e.witch.statuses[0].duration, 2)
	e.hand = [K.card(1, [K.status_fx(1, 2, R.SELF)])]
	e.mana = 1
	e.play_card(0)
	assert_eq(e.witch.statuses.size(), 1, "refreshed, not stacked")
	e.end_turn()
	assert_eq(e.witch.statuses[0].duration, 1)


func test_shared_status_template_is_not_mutated() -> void:
	var fx: ApplyStatusEffect = K.status_fx(2, 2, R.SELF)
	var e: CombatEngine = K.engine([K.enemy(50)], [K.card(0, [fx])])
	e.play_card(0)
	e.end_turn()
	assert_eq(fx.status.duration, 2, "template untouched")


## Rule: an encounter's start effects resolve once when the fight starts.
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


## Rule: effects describe themselves for card texts.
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
