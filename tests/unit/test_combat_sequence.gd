extends GutTest
## Sequence rules (SDD 7.3, 7.4, 10.9): ordering, strict ascending cost, replay, break, persistence,
## enemy entries, replay timing setting.

const K = preload("res://tests/support/combat_test_kit.gd")
const R = Targeting.Rule


func _idle() -> EnemyData:
	return K.enemy(100)


func test_ascending_costs_extend_and_replay_everything() -> void:
	var c0: CardData = K.card(0, [K.dmg(2)])
	var c1: CardData = K.card(1, [K.dmg(3)])
	var c2: CardData = K.card(2, [K.dmg(5)])
	var e: CombatEngine = K.engine([_idle()], [c0, c1, c2])
	e.mana = 3
	assert_true(e.play_card(0))
	assert_eq(e.enemies[0].health, 98, "first card: 2 once")
	assert_true(e.play_card(0))
	assert_eq(e.enemies[0].health, 93, "second play replays c0 (2) + c1 (3)")
	assert_true(e.play_card(0))
	assert_eq(e.enemies[0].health, 83, "third play replays 2 + 3 + 5")
	assert_eq(e.sequence.entries.size(), 3)
	assert_eq(e.sequence.last_player_cost(), 2)


func test_new_card_resolves_once_not_twice() -> void:
	var e: CombatEngine = K.engine([_idle()], [K.card(0, [K.dmg(5)])])
	e.play_card(0)
	assert_eq(e.enemies[0].health, 95)
	assert_eq(K.count_events(e, CombatEvent.Type.ACTIVATION), 1)


func test_equal_cost_breaks_and_starts_new_sequence() -> void:
	var a: CardData = K.card(1, [K.dmg(3)])
	var b: CardData = K.card(1, [K.dmg(7)])
	var e: CombatEngine = K.engine([_idle()], [a, b])
	e.mana = 2
	e.play_card(0)
	e.play_card(0)
	assert_eq(e.enemies[0].health, 90, "no replay of a: 3 + 7 only")
	assert_eq(e.sequence.entries.size(), 1)
	assert_eq(e.sequence.entries[0].card, b)
	assert_eq(K.count_events(e, CombatEvent.Type.SEQUENCE_BROKEN), 1)


func test_lower_cost_breaks_a_long_sequence() -> void:
	var cards: Array[CardData] = [K.card(0, [K.dmg(1)]), K.card(1, [K.dmg(1)]), K.card(2, [K.dmg(1)]), K.card(1, [K.dmg(10)])]
	var e: CombatEngine = K.engine([_idle()], cards)
	e.mana = 4
	for i: int in 4:
		e.play_card(0)
	assert_eq(e.sequence.entries.size(), 1, "broken sequence restarted")
	var broke: CombatEvent
	for ev: CombatEvent in e.event_log:
		if ev.type == CombatEvent.Type.SEQUENCE_BROKEN:
			broke = ev
	assert_eq(broke.entries_removed.size(), 3)
	assert_eq(e.enemies[0].health, 100 - 1 - 2 - 3 - 10)


func test_playing_pays_cost_and_moves_card_to_discard() -> void:
	var c: CardData = K.card(2, [K.dmg(1)])
	var e: CombatEngine = K.engine([_idle()], [c])
	e.mana = 3
	e.play_card(0)
	assert_eq(e.mana, 1)
	assert_eq(e.hand.size(), 0)
	assert_eq(e.discard_pile, [c])


func test_unaffordable_card_cannot_be_played() -> void:
	var e: CombatEngine = K.engine([_idle()], [K.card(2, [K.dmg(1)])])
	e.mana = 1
	assert_false(e.can_play(0))
	assert_false(e.play_card(0))
	assert_eq(e.hand.size(), 1)
	assert_eq(e.preview_play(e.hand[0]), CombatEngine.PlayPreview.UNAFFORDABLE)


func test_preview_extend_vs_break() -> void:
	var e: CombatEngine = K.engine([_idle()], [K.card(2, [K.dmg(1)]), K.card(2, [K.dmg(1)]), K.card(3, [K.dmg(1)])])
	e.mana = 9
	assert_eq(e.preview_play(e.hand[0]), CombatEngine.PlayPreview.EXTEND, "empty sequence")
	e.play_card(0)
	assert_eq(e.preview_play(e.hand[0]), CombatEngine.PlayPreview.BREAK, "equal cost")
	assert_eq(e.preview_play(e.hand[1]), CombatEngine.PlayPreview.EXTEND)


func test_sacrificed_cards_do_not_enter_sequence() -> void:
	var c: CardData = K.card(2, [K.dmg(9)], 3)
	var e: CombatEngine = K.engine([_idle()], [c])
	assert_true(e.sacrifice_card(0))
	assert_eq(e.mana, 3)
	assert_eq(e.sequence.entries.size(), 0)
	assert_eq(e.discard_pile, [c])
	assert_eq(e.enemies[0].health, 100)


func test_sequence_persists_across_turns() -> void:
	var e: CombatEngine = K.engine([_idle()], [K.card(0, [K.dmg(2)])])
	e.play_card(0)
	e.end_turn()
	assert_eq(e.turn, 2)
	assert_eq(e.sequence.entries.size(), 1)


func test_enemy_entry_replays_on_player_extension_and_ignores_order() -> void:
	var slam: EnemyActionData = K.action([K.dmg(4)])
	var e: CombatEngine = K.engine([K.enemy(100, [slam])], [K.card(2, [K.dmg(1)]), K.card(3, [K.dmg(1)])])
	e.mana = 5
	e.play_card(0)
	e.end_turn()
	assert_eq(e.witch.health, 36, "enemy resolved once on its turn")
	assert_eq(e.sequence.entries.size(), 2)
	assert_true(e.sequence.entries[1].is_enemy())
	assert_eq(e.sequence.last_player_cost(), 2, "enemy entry has no cost")
	e.hand = [K.card(3, [K.dmg(1)])]
	e.mana = 3
	e.play_card(0)
	assert_eq(e.witch.health, 32, "enemy entry replayed once more")
	assert_eq(e.sequence.entries.size(), 3)


func test_break_clears_enemy_entries_too() -> void:
	var slam: EnemyActionData = K.action([K.dmg(4)])
	var e: CombatEngine = K.engine([K.enemy(100, [slam])], [K.card(2, [K.dmg(1)])])
	e.mana = 2
	e.play_card(0)
	e.end_turn()
	e.hand = [K.card(1, [K.dmg(1)])]
	e.mana = 1
	e.play_card(0)
	assert_eq(e.sequence.entries.size(), 1, "enemy entry cleared with the break")
	assert_eq(e.witch.health, 36, "and not replayed")


func test_enemy_entries_vanish_when_enemy_dies() -> void:
	var slam: EnemyActionData = K.action([K.dmg(4)])
	var weak: EnemyData = K.enemy(3, [slam], "Weak")
	var strong: EnemyData = K.enemy(100, [slam], "Strong")
	var e: CombatEngine = K.engine([weak, strong], [K.card(0, [K.dmg(5)])])
	e.end_turn()
	assert_eq(e.sequence.entries.size(), 2, "both enemies added entries")
	e.hand = [K.card(0, [K.dmg(5)])]
	e.play_card(0)
	assert_eq(e.enemies.size(), 1)
	assert_eq(e.sequence.entries.size(), 2, "weak's entry removed, new card added")
	for entry: SequenceEntry in e.sequence.entries:
		assert_ne(entry.owner.display_name, "Weak")
	assert_eq(K.count_events(e, CombatEvent.Type.ENTRY_REMOVED), 1)


func test_default_timing_enemy_entry_resolves_once() -> void:
	var slam: EnemyActionData = K.action([K.dmg(4)])
	var e: CombatEngine = K.engine([K.enemy(100, [slam])], [K.card(0, [K.dmg(2)])])
	e.play_card(0)
	e.end_turn()
	assert_eq(e.witch.health, 36)
	assert_eq(e.enemies[0].health, 98, "player entry not replayed by the enemy's addition")


func test_alternative_timing_enemy_addition_replays_everything() -> void:
	var s := CombatSettings.new()
	s.timing = CombatSettings.Timing.ALL_ADDS_REPLAY
	var slam: EnemyActionData = K.action([K.dmg(4)])
	var e: CombatEngine = K.engine([K.enemy(100, [slam])], [K.card(0, [K.dmg(2)])], [], [], s)
	e.play_card(0)
	e.end_turn()
	assert_eq(e.witch.health, 36)
	assert_eq(e.enemies[0].health, 96, "player entry replayed during the enemy's turn")


func test_replay_flag_in_events() -> void:
	var e: CombatEngine = K.engine([_idle()], [K.card(0, [K.dmg(1)]), K.card(1, [K.dmg(1)])])
	e.mana = 1
	e.play_card(0)
	e.play_card(0)
	var flags: Array[bool] = []
	for ev: CombatEvent in e.event_log:
		if ev.type == CombatEvent.Type.ACTIVATION:
			flags.append(ev.replay)
	assert_eq(flags, [false, true, false])


func test_take_events_returns_only_new_events() -> void:
	var e: CombatEngine = K.engine([_idle()], [K.card(0, [K.dmg(1)])])
	e.take_events()
	e.play_card(0)
	var fresh: Array[CombatEvent] = e.take_events()
	assert_gt(fresh.size(), 0)
	assert_eq(e.take_events().size(), 0)
