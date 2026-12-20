extends GutTest
## Effect library, targeting, block, heal, draw, statuses: one broad test per rule, so a redesign of a rule means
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
func _play(foes: Array[EnemyData], effects: Array[CardEffect]) -> CombatEngine:
	var e: CombatEngine = K.engine(foes, [K.card(0, effects)])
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
	assert_eq(K.cards_in_fight(e), 2, "no card made up")
	assert_gte(e.hand.size(), 1)
	e = K.engine([K.enemy(50)], [])
	e.draw_cards(5)
	assert_eq(e.hand.size(), 0, "no cards at all: draws nothing")


## Rule (SDD 6 FR-7): every status lasts until the end of its owner's turn. One the witch gives herself ends with her
## turn (STATUS_EXPIRED before the enemy turn starts).
func test_status_the_witch_gives_herself_expires_at_the_end_of_her_turn() -> void:
	var e: CombatEngine = K.engine([K.enemy(50)], [K.card(0, [K.status_fx(1, 1, R.SELF)])])
	e.play_card(0)
	assert_eq(e.witch.statuses.filter(func(st: StatusEffect) -> bool: return not st is MoonlightStatus).size(), 1)
	var mark: int = e.event_log.size()
	e.end_turn()
	assert_eq(e.witch.statuses.size(), 0, "expired at the end of her turn")
	var expired_at: int = -1
	var enemy_turn_at: int = -1
	for i: int in range(mark, e.event_log.size()):
		var ev: CombatEvent = e.event_log[i]
		if ev.type == CombatEvent.Type.STATUS_EXPIRED and ev.target == e.witch and expired_at < 0:
			expired_at = i
		if ev.type == CombatEvent.Type.ENEMY_TURN_STARTED and enemy_turn_at < 0:
			enemy_turn_at = i
	assert_true(expired_at >= 0 and expired_at < enemy_turn_at, "expires before the enemy turn")


## Rule: a status an enemy puts on the witch during its turn lasts through her next turn and expires at its end.
func test_status_an_enemy_gives_the_witch_lasts_through_her_next_turn() -> void:
	var curse: EnemyActionData = K.action([K.status_fx(2, 1, R.OPPONENT_FRONT)], R.OPPONENT_FRONT, "Curse")
	var foe: EnemyData = K.enemy(50, [curse, K.action([K.blk(1)], R.SELF)])
	var e: CombatEngine = K.engine([foe], [K.card(0, [K.dmg(3)])])
	e.end_turn()
	assert_eq(e.witch.statuses.size(), 1, "still on her during her next turn")
	var health: int = e.enemies[0].health
	e.play_card(0)
	assert_eq(e.enemies[0].health, health - (3 + 2), "it works during her turn")
	e.end_turn()
	assert_eq(e.witch.statuses.size(), 0, "expired at the end of that turn")


## Rule: a status the witch puts on an enemy affects that enemy's next action, then expires at the end of its turn.
func test_status_the_witch_gives_an_enemy_covers_its_next_turn() -> void:
	var foe: EnemyData = K.enemy(30, [K.action([K.dmg(4)])])
	var e: CombatEngine = K.engine([foe], [K.card(0, [K.status_fx(2, 1, R.OPPONENT_FRONT)])])
	var health: int = e.witch.health
	e.play_card(0)
	assert_eq(e.intent_damage(e.enemies[0]), 4 + 2, "the intent shows the buffed damage")
	e.end_turn()
	assert_eq(e.witch.health, health - 6, "buffed hit on its next turn")
	assert_eq(e.enemies[0].statuses.size(), 0, "expired at the end of its turn")
	e.end_turn()
	assert_eq(e.witch.health, health - 6 - 4, "plain hit again")


## Rule: re-applying a status adds stacks (a replay re-applies it); STATUS_APPLIED carries the stack count after.
func test_reapplying_a_status_adds_stacks() -> void:
	var e: CombatEngine = K.engine([K.enemy(50)], [K.card(0, [K.status_fx(1, 2, R.OPPONENT_FRONT)]), K.card(1, [])])
	e.mana = 1
	e.play_card(0)
	e.play_card(0)
	assert_eq(e.enemies[0].statuses.size(), 1, "one status")
	assert_eq(e.enemies[0].statuses[0].stacks, 4, "2 stacks, then 2 more from the replay")
	var last_applied: int = 0
	for ev: CombatEvent in e.event_log:
		if ev.type == CombatEvent.Type.STATUS_APPLIED and ev.target == e.enemies[0]:
			last_applied = ev.amount
	assert_eq(last_applied, 4)


## Rule: a flat damage-up status (Rally) adds its bonus per stack.
func test_rally_bonus_times_stacks() -> void:
	var foe: EnemyData = K.enemy(30, [K.action([K.dmg(4)])])
	var e: CombatEngine = K.engine([foe], [K.card(0, [K.status_fx(2, 3, R.OPPONENT_FRONT)])])
	var health: int = e.witch.health
	e.play_card(0)
	e.end_turn()
	assert_eq(e.witch.health, health - (4 + 2 * 3))


## Rule (FR-20): Frail takes 10% per stack off direct hits, rounded down (4 -> 3.6 -> 3), and off block gained (5 -> 4.5 -> 4).
func test_frail_rounds_down_damage_and_block() -> void:
	var foe: EnemyData = K.enemy(30, [K.action([K.dmg(4), K.blk(5, R.SELF)])])
	var e: CombatEngine = K.engine([foe], [K.card(0, [K.frail_fx(1, R.OPPONENT_FRONT)])])
	var health: int = e.witch.health
	e.play_card(0)
	assert_eq(e.intent_damage(e.enemies[0]), 3, "the intent shows the cut hit")
	e.end_turn()
	assert_eq(e.witch.health, health - 3)
	assert_eq(e.enemies[0].block, 4, "block gained is cut too")


## Rule: Frail floors at 0 damage however many stacks.
func test_frail_floors_damage_at_zero() -> void:
	var foe: EnemyData = K.enemy(30, [K.action([K.dmg(4)])])
	var e: CombatEngine = K.engine([foe], [K.card(0, [K.frail_fx(15, R.OPPONENT_FRONT)])])
	var health: int = e.witch.health
	e.play_card(0)
	assert_eq(e.intent_damage(e.enemies[0]), 0)
	e.end_turn()
	assert_eq(e.witch.health, health)


## Rule: damage order (base + flat) x Sequence Might x Frail, rounded once at the end: base 10 with a 1.5 tier is 15;
## with Frail 1 on the witch it is floor(13.5) = 13.
func test_damage_order_sequence_might_then_frail() -> void:
	var passives := WitchPassives.new()
	passives.sequence_damage = {1: 1.5}
	var e: CombatEngine = K.engine([K.enemy(100)], [K.card(0, [K.dmg(10)])])
	e.witch_passives = passives
	e.play_card(0)
	assert_eq(e.enemies[0].health, 100 - 15)
	e = K.engine([K.enemy(100)], [K.card(0, [K.dmg(10)])])
	e.witch_passives = passives
	e.witch.add_status(K.frail_status(), 1)
	e.play_card(0)
	assert_eq(e.enemies[0].health, 100 - 13)


func test_shared_status_template_is_not_mutated() -> void:
	var fx: ApplyStatusEffect = K.status_fx(2, 2, R.SELF)
	var e: CombatEngine = K.engine([K.enemy(50)], [K.card(0, [fx]), K.card(1, [])])
	e.mana = 1
	e.play_card(0)
	e.play_card(0)
	assert_eq(e.witch.statuses[0].stacks, 4)
	e.end_turn()
	assert_eq(fx.status.stacks, 1, "template untouched")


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
	assert_eq(K.blk(4).describe(), "Gain 4 block")
	assert_eq(K.heal(2).describe(), "Heal 2")
	assert_eq(K.draw(1).describe(), "Draw 1 card")
	assert_eq(K.draw(2).describe(), "Draw 2 cards")
	assert_eq(K.mana(2).describe(), "Gain 2 mana")
	var after: DamageEffect = K.dmg(7)
	after.timing = CardEffect.Timing.AFTERIMAGE
	assert_eq(after.rules_text(), "Afterimage: Deal 7 damage")
