extends GutTest
## Sequence rules (SDD 7.3, 7.4, 10.9, PRD sequence-combinations): combinations (ascending, same
## cost, same colour), replay, break, persistence, enemy entries, replay timing and combination settings.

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


func test_card_fitting_no_combination_breaks_and_starts_new_sequence() -> void:
	var a: CardData = K.card(1, [K.dmg(3)], 1, R.OPPONENT_FRONT, "", CardData.Kind.ATTACK)
	var b: CardData = K.card(2, [K.dmg(4)], 1, R.OPPONENT_FRONT, "", CardData.Kind.DEFENSE)
	var c: CardData = K.card(4, [K.dmg(7)], 1, R.OPPONENT_FRONT, "", CardData.Kind.UTILITY)
	var e: CombatEngine = K.engine([_idle()], [a, b, c])
	e.mana = 7
	e.play_card(e.hand.find(a))
	e.play_card(e.hand.find(b))
	assert_eq(e.enemies[0].health, 100 - 3 - 3 - 4)
	e.play_card(e.hand.find(c))
	assert_eq(e.enemies[0].health, 90 - 7, "2 then 4 in another colour: break, only c resolves")
	assert_eq(e.sequence.entries.size(), 1)
	assert_eq(e.sequence.entries[0].card, c)
	assert_eq(K.count_events(e, CombatEvent.Type.SEQUENCE_BROKEN), 1)


func test_big_drop_breaks_a_long_sequence() -> void:
	# Costs 1, 2, 3 then 1: a drop of 2, in a different colour (the kit colours cards by cost).
	var cards: Array[CardData] = [K.card(1, [K.dmg(1)]), K.card(2, [K.dmg(1)]), K.card(3, [K.dmg(1)]), K.card(1, [K.dmg(10)], 1, R.OPPONENT_FRONT, "", CardData.Kind.UTILITY)]
	var e: CombatEngine = K.engine([_idle()], [])
	e.hand = cards.duplicate()
	e.mana = 7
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
	var e: CombatEngine = K.engine([_idle()], [])
	e.hand = [K.card(2, [K.dmg(1)]), K.card(2, [K.dmg(1)]), K.card(3, [K.dmg(1)]), K.card(5, [K.dmg(1)], 1, R.OPPONENT_FRONT, "", CardData.Kind.ATTACK)]
	e.mana = 20
	assert_eq(e.preview_play(e.hand[0]), CombatEngine.PlayPreview.EXTEND, "empty sequence")
	e.play_card(0)
	assert_eq(e.preview_play(e.hand[0]), CombatEngine.PlayPreview.EXTEND, "equal cost: same cost")
	assert_eq(e.preview_play(e.hand[1]), CombatEngine.PlayPreview.EXTEND, "one higher: ascending")
	assert_eq(e.preview_play(e.hand[2]), CombatEngine.PlayPreview.BREAK, "2 then 5 in another colour")
	assert_eq(e.preview_combinations(e.hand[2]), [] as Array[SequenceTracker.Combination])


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
	assert_eq(e.sequence.entries.size(), 2)
	e.hand = [K.card(4, [K.dmg(1)])]
	e.mana = 4
	e.play_card(0)
	assert_eq(e.sequence.entries.size(), 1, "2 then 4 in another colour: break clears the enemy entry too")
	assert_eq(e.witch.health, 36, "and it is not replayed")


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


#region Combinations (PRD sequence-combinations)
func _c(cost: int, kind: CardData.Kind) -> CardData:
	return K.card(cost, [K.dmg(1)], 1, R.OPPONENT_FRONT, "", kind)


## Plays [param cards] in order with plenty of mana; returns the engine.
func _play_all(cards: Array[CardData], settings: CombatSettings = null) -> CombatEngine:
	var e: CombatEngine = K.engine([_idle()], [], [], [], settings)
	e.hand = cards.duplicate()
	e.mana = 99
	for i: int in cards.size():
		assert_true(e.play_card(0))
	return e


func test_ascending_same_cost_and_same_colour_all_extend() -> void:
	var A := CardData.Kind.ATTACK
	var D := CardData.Kind.DEFENSE
	var U := CardData.Kind.UTILITY
	var cases: Dictionary = {
		"ascending": [_c(0, A), _c(1, D), _c(2, U)],
		"same cost": [_c(2, A), _c(2, D), _c(2, U), _c(2, A)],
		"same colour, any cost": [_c(5, D), _c(0, D), _c(3, D)],
	}
	for label: String in cases:
		var cards: Array[CardData] = []
		cards.assign(cases[label])
		var e: CombatEngine = _play_all(cards)
		assert_eq(e.sequence.entries.size(), cards.size(), "%s keeps every card" % label)
		assert_eq(K.count_events(e, CombatEvent.Type.SEQUENCE_BROKEN), 0, label)


func test_combinations_mix_freely_along_a_sequence() -> void:
	var A := CardData.Kind.ATTACK
	var D := CardData.Kind.DEFENSE
	var U := CardData.Kind.UTILITY
	# up, same cost, colour (down), colour jump up, up, same cost, colour jump down
	var cards: Array[CardData] = [_c(1, A), _c(2, D), _c(2, U), _c(1, U), _c(4, U), _c(5, D), _c(5, A), _c(0, A)]
	var e: CombatEngine = _play_all(cards)
	assert_eq(K.count_events(e, CombatEvent.Type.SEQUENCE_BROKEN), 0)
	assert_eq(e.sequence.entries.size(), cards.size())


func test_only_the_previous_player_card_matters() -> void:
	var C := SequenceTracker.Combination
	var e: CombatEngine = _play_all([_c(1, CardData.Kind.ATTACK), _c(2, CardData.Kind.DEFENSE)])
	assert_eq(e.preview_combinations(_c(3, CardData.Kind.DEFENSE)), [C.ASCENDING, C.SAME_KIND] as Array[SequenceTracker.Combination])
	assert_eq(e.preview_play(_c(1, CardData.Kind.UTILITY)), CombatEngine.PlayPreview.BREAK, "a step down no longer links")
	assert_eq(e.preview_combinations(_c(2, CardData.Kind.UTILITY)), [C.SAME_COST] as Array[SequenceTracker.Combination])
	assert_eq(e.preview_play(_c(0, CardData.Kind.ATTACK)), CombatEngine.PlayPreview.BREAK, "the first card's colour no longer counts")


func test_linking_costs_stay_inside_the_card_range() -> void:
	var e: CombatEngine = _play_all([_c(0, CardData.Kind.ATTACK)])
	var last: SequenceEntry = SequenceTracker.last_player_in(e.sequence.entries)
	assert_eq(e.sequence.linking_costs(last), [0, 1] as Array[int])
	e = _play_all([_c(5, CardData.Kind.ATTACK)])
	last = SequenceTracker.last_player_in(e.sequence.entries)
	assert_eq(e.sequence.linking_costs(last), [5] as Array[int])


func test_cost_step_setting_widens_ascending() -> void:
	var s := CombatSettings.new()
	s.max_cost_step = 2
	var e: CombatEngine = _play_all([_c(1, CardData.Kind.ATTACK), _c(3, CardData.Kind.DEFENSE), _c(5, CardData.Kind.UTILITY)], s)
	assert_eq(K.count_events(e, CombatEvent.Type.SEQUENCE_BROKEN), 0)
	assert_eq(e.preview_play(_c(2, CardData.Kind.ATTACK)), CombatEngine.PlayPreview.BREAK, "a drop never links")


func test_descending_is_off_by_default() -> void:
	assert_false(CombatSettings.new().allow_descending)
	assert_false(CombatEngine.load_default_settings().allow_descending, "off in the game's settings")
	var e: CombatEngine = _play_all([_c(3, CardData.Kind.ATTACK), _c(2, CardData.Kind.DEFENSE)])
	assert_eq(K.count_events(e, CombatEvent.Type.SEQUENCE_BROKEN), 1)


func test_descending_replays_whole_sequence_when_switched_on() -> void:
	var s := CombatSettings.new()
	s.allow_descending = true
	var e: CombatEngine = K.engine([_idle()], [], [], [], s)
	e.hand = [K.card(3, [K.dmg(5)]), K.card(2, [K.dmg(3)]), K.card(1, [K.dmg(2)])]
	e.mana = 6
	e.play_card(0)
	e.play_card(0)
	e.play_card(0)
	assert_eq(e.enemies[0].health, 100 - 5 - (5 + 3) - (5 + 3 + 2))


func test_enemy_entries_are_ignored_by_combinations() -> void:
	var slam: EnemyActionData = K.action([K.dmg(1)])
	var e: CombatEngine = K.engine([K.enemy(100, [slam])], [K.card(2, [K.dmg(1)])])
	e.mana = 2
	e.play_card(0)
	e.end_turn()
	assert_true(e.sequence.entries[1].is_enemy())
	e.hand = [_c(3, CardData.Kind.DEFENSE), _c(0, CardData.Kind.ATTACK)]
	e.mana = 9
	assert_eq(e.preview_play(e.hand[0]), CombatEngine.PlayPreview.EXTEND, "2, enemy, 3: ascending")
	e.play_card(0)
	assert_eq(e.sequence.entries.size(), 3)
	assert_eq(e.preview_play(e.hand[0]), CombatEngine.PlayPreview.BREAK, "3 then 0 in another colour")


func test_only_enemy_entries_accept_any_card() -> void:
	var e: CombatEngine = K.engine([K.enemy(100, [K.action([K.dmg(1)])])], [])
	e.end_turn()
	assert_eq(e.sequence.entries.size(), 1)
	assert_false(e.sequence.has_player_entries())
	e.hand = [_c(3, CardData.Kind.UTILITY)]
	e.mana = 3
	assert_eq(e.preview_play(e.hand[0]), CombatEngine.PlayPreview.EXTEND)
	e.play_card(0)
	assert_eq(e.sequence.entries.size(), 2, "enemy entry kept")


func test_settings_switch_combinations_off() -> void:
	var s := CombatSettings.new()
	s.allow_descending = false
	s.allow_same_cost = false
	s.allow_same_kind = false
	var e: CombatEngine = _play_all([_c(3, CardData.Kind.ATTACK), _c(2, CardData.Kind.ATTACK)], s)
	assert_eq(K.count_events(e, CombatEvent.Type.SEQUENCE_BROKEN), 1, "only ascending: 3 then 2 breaks")
	s = CombatSettings.new()
	s.allow_ascending = false
	e = _play_all([_c(1, CardData.Kind.ATTACK), _c(2, CardData.Kind.DEFENSE)], s)
	assert_eq(K.count_events(e, CombatEvent.Type.SEQUENCE_BROKEN), 1, "ascending off: 1 then 2 breaks")
	s = CombatSettings.new()
	s.allow_same_cost = false
	e = _play_all([_c(2, CardData.Kind.ATTACK), _c(2, CardData.Kind.DEFENSE)], s)
	assert_eq(K.count_events(e, CombatEvent.Type.SEQUENCE_BROKEN), 1, "same cost off")
	s = CombatSettings.new()
	s.allow_same_kind = false
	e = _play_all([_c(0, CardData.Kind.ATTACK), _c(4, CardData.Kind.ATTACK)], s)
	assert_eq(K.count_events(e, CombatEvent.Type.SEQUENCE_BROKEN), 1, "same colour off")
	var none := CombatSettings.new()
	none.allow_ascending = false
	none.allow_descending = false
	none.allow_same_cost = false
	none.allow_same_kind = false
	assert_eq(none.allowed_combinations().size(), 0)
	e = _play_all([_c(1, CardData.Kind.ATTACK), _c(1, CardData.Kind.ATTACK)], none)
	assert_eq(K.count_events(e, CombatEvent.Type.SEQUENCE_BROKEN), 1, "nothing allowed: every second card breaks")
	assert_eq(e.sequence.entries.size(), 1)


func test_clone_keeps_allowed_combinations() -> void:
	var s := CombatSettings.new()
	s.allow_same_kind = false
	s.max_cost_step = 3
	var e: CombatEngine = K.engine([_idle()], [], [], [], s)
	var copy: CombatEngine = e.clone()
	assert_eq(copy.sequence.allowed, e.sequence.allowed)
	assert_false(copy.sequence.allowed.has(SequenceTracker.Combination.SAME_KIND))
	assert_eq(copy.sequence.cost_step, 3)
#endregion
