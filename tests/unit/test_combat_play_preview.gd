extends GutTest
## CombatEngine.preview_play_outcome: the drag-over preview of a play (and its sequence replay) on a clone.

const K = preload("res://tests/support/combat_test_kit.gd")
const R = Targeting.Rule


func _idle(hp: int, title: String = "Foe") -> EnemyData:
	return K.enemy(hp, [K.action([K.blk(1, R.SELF)])], title)


func _snapshot(e: CombatEngine) -> String:
	var parts: PackedStringArray = [str(e.mana), str(e.turn), str(e.witch.health), str(e.witch.block), str(e.witch.sugar),
		str(e.hand.size()), str(e.discard_pile.size()), str(e.draw_pile.size()), str(e.sequence.entries.size()),
		str(e.event_log.size()), str(e.rng.state), str(e.outcome), str(e.enemies.size())]
	for foe: Combatant in e.enemies:
		parts.append("%d/%d" % [foe.health, foe.block])
	for entry: SequenceEntry in e.sequence.entries:
		parts.append(str(entry.times_resolved))
	return "|".join(parts)


func test_reports_damage_and_kills_per_enemy_including_the_replay() -> void:
	# First card already in the sequence hits the front for 3; the new card (cost 2, ascending) hits the front for 4.
	var first: CardData = K.card(1, [K.dmg(3)])
	var second: CardData = K.card(2, [K.dmg(4)])
	var e: CombatEngine = K.with_mana(K.engine([_idle(9, "Front"), _idle(20, "Back")], [first, second]), 3)
	e.play_card(0)
	var front: Combatant = e.enemies[0]
	var back: Combatant = e.enemies[1]
	assert_eq(front.health, 6)
	var preview: PlayOutcomePreview = e.preview_play_outcome(0)
	assert_not_null(preview)
	assert_eq(preview.card, second)
	assert_true(preview.extends_sequence)
	assert_eq(preview.enemies.size(), 2)
	var f: PlayOutcomePreview.EnemyOutcome = preview.outcome_for(front)
	assert_eq(f.enemy, front, "outcomes point at the real engine's combatants")
	assert_eq(f.health_lost, 6, "3 from the replay, then the new card's 4 take the last 3")
	assert_true(f.dies)
	assert_eq(f.health_after, 0)
	var b: PlayOutcomePreview.EnemyOutcome = preview.outcome_for(back)
	assert_eq(b.health_lost, 0, "damage does not carry over to the next enemy")
	assert_false(b.dies)
	assert_eq(b.health_after, 20)
	assert_eq(preview.kills(), 1)
	assert_false(preview.fight_won)


func test_reports_block_lost_and_fight_won() -> void:
	var e: CombatEngine = K.with_mana(K.engine([_idle(5)], [K.card(1, [K.dmg(8)])]), 1)
	e.enemies[0].block = 2
	var preview: PlayOutcomePreview = e.preview_play_outcome(0)
	var foe: PlayOutcomePreview.EnemyOutcome = preview.enemies[0]
	assert_eq(foe.block_lost, 2)
	assert_eq(foe.health_lost, 5, "health lost is capped by the health there is")
	assert_eq(foe.total_damage(), 7)
	assert_true(foe.dies)
	assert_true(preview.fight_won)
	assert_eq(e.outcome, CombatEngine.Outcome.ONGOING, "the real fight goes on")
	assert_eq(e.enemies[0].health, 5)


func test_reports_witch_block_heal_and_self_damage() -> void:
	var card: CardData = K.card(1, [K.blk(5), K.heal(4), K.dmg(2, R.SELF), K.sugar(2)])
	var e: CombatEngine = K.with_mana(K.engine([_idle(30)], [card], [], [], null, 30), 1)
	var preview: PlayOutcomePreview = e.preview_play_outcome(0)
	assert_eq(preview.witch_block_gained, 5)
	assert_eq(preview.witch_healed, 4)
	assert_eq(preview.witch_block_lost, 2, "the self-damage hits her new block")
	assert_eq(preview.witch_health_lost, 0)
	assert_eq(preview.witch_block_after, 3)
	assert_eq(preview.witch_health_after, 34)
	assert_eq(preview.witch_sugar_gained, 2)
	assert_eq(preview.enemies[0].health_lost, 0)
	assert_false(preview.fight_lost)


func test_unaffordable_or_illegal_play_has_no_preview() -> void:
	var e: CombatEngine = K.with_mana(K.engine([_idle(30)], [K.card(3, [K.dmg(1)])]), 2)
	assert_null(e.preview_play_outcome(0), "cost 3 with 2 mana")
	assert_null(e.preview_play_outcome(5), "no such hand card")
	assert_null(e.preview_play_outcome(-1))


func test_preview_never_touches_the_real_engine_or_its_rng() -> void:
	var deck: Array[CardData] = []
	for i: int in 6:
		deck.append(K.card(0, [K.dmg(1)], R.OPPONENT_FRONT, "D%d" % i))
	var e: CombatEngine = K.with_mana(K.engine([_idle(40), _idle(40)], [K.card(0, [K.dmg(2)]), K.card(1, [K.dmg(3, R.OPPONENT_ALL), K.draw(2)])], deck), 3)
	e.play_card(0)
	var before: String = _snapshot(e)
	var hand_before: Array[CardData] = e.hand.duplicate()
	var draw_before: Array[CardData] = e.draw_pile.duplicate()
	var preview: PlayOutcomePreview = e.preview_play_outcome(0)
	assert_not_null(preview)
	assert_eq(_snapshot(e), before, "no state, event or RNG change")
	assert_eq(e.hand, hand_before)
	assert_eq(e.draw_pile, draw_before)
	# The real play then does what the preview said.
	var front: Combatant = e.enemies[0]
	var back: Combatant = e.enemies[1]
	var expect_front: int = front.health - preview.outcome_for(front).health_lost
	var expect_back: int = back.health - preview.outcome_for(back).health_lost
	e.play_card(0)
	assert_eq(front.health, expect_front)
	assert_eq(back.health, expect_back)


func test_preview_ignores_auto_end_turn_and_the_enemy_turn() -> void:
	# The last hand card: playing it for real ends the turn and the enemy hits back. The preview stops at the play.
	var slam: EnemyActionData = K.action([K.dmg(5)])
	var e: CombatEngine = K.auto_end(K.with_mana(K.engine([K.enemy(30, [slam])], [K.card(1, [K.dmg(1)])]), 1))
	var preview: PlayOutcomePreview = e.preview_play_outcome(0)
	assert_eq(preview.witch_health_lost, 0, "no enemy turn in the preview")
	assert_eq(preview.witch_health_after, e.witch.health)
	assert_true(e.settings.auto_end_turn, "the engine's settings are not changed")
	e.play_card(0)
	assert_eq(e.turn, 2, "the real play did end the turn")


func test_enemy_that_dies_to_the_replay_is_reported_once_and_the_new_card_hits_the_next() -> void:
	var e: CombatEngine = K.with_mana(K.engine([_idle(4), _idle(10)], [K.card(1, [K.dmg(2)]), K.card(1, [K.dmg(2)])]), 2)
	e.play_card(0)
	var preview: PlayOutcomePreview = e.preview_play_outcome(0)
	assert_eq(preview.kills(), 1)
	assert_true(preview.enemies[0].dies)
	assert_eq(preview.enemies[0].health_lost, 2)
	assert_false(preview.enemies[1].dies)
	assert_eq(preview.enemies[1].health_lost, 2, "the new card resolves after the death and hits the new front")
