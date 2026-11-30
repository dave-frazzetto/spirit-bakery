extends RoutedTest
## Combat juice: ability sounds (CombatSfx + data/combat/combat_sfx.tres) and sequence-length VFX (SequenceJuice).

const K = preload("res://tests/support/combat_test_kit.gd")
const D = preload("res://tests/support/combat_scene_driver.gd")
const COLUMN_SCENE: PackedScene = preload("res://features/combat/scenes/sequence_column.tscn")


func _column() -> SequenceColumn:
	var column: SequenceColumn = COLUMN_SCENE.instantiate()
	add_child_autofree(column)
	return column


func _entries(count: int) -> Array[SequenceEntry]:
	var out: Array[SequenceEntry] = []
	for i: int in count:
		out.append(SequenceEntry.of_card(K.card(i % 6, [K.dmg(1)]), Combatant.make_witch(10, 10)))
	return out


func test_tiers_follow_the_sequence_length() -> void:
	var juice: SequenceJuice = _column().get_juice()
	var expected: Dictionary = {0: SequenceJuice.Tier.NONE, 1: SequenceJuice.Tier.NONE, 2: SequenceJuice.Tier.GLOW, 3: SequenceJuice.Tier.GLOW,
		4: SequenceJuice.Tier.FIRE, 6: SequenceJuice.Tier.FIRE, 7: SequenceJuice.Tier.FIREWORKS, 12: SequenceJuice.Tier.FIREWORKS}
	for n: int in expected:
		assert_eq(juice.tier_for(n), expected[n], "length %d" % n)


func test_column_grows_through_glow_fire_and_fireworks_then_calms_down() -> void:
	var column: SequenceColumn = _column()
	var juice: SequenceJuice = column.get_juice()
	var entries: Array[SequenceEntry] = _entries(7)
	column.add_entry(entries[0])
	assert_false(juice.is_glowing(), "one card: no vfx")
	column.add_entry(entries[1])
	assert_true(juice.is_glowing(), "two cards glow")
	assert_false(juice.is_burning())
	for i: int in range(2, 4):
		column.add_entry(entries[i])
	assert_true(juice.is_burning(), "four cards burn")
	assert_false(juice.is_shaking())
	for i: int in range(4, 7):
		column.add_entry(entries[i])
	assert_eq(juice.tier, SequenceJuice.Tier.FIREWORKS)
	assert_true(juice.is_shaking(), "seven cards shake")
	await wait_seconds(0.6)
	assert_gt(juice.get_firework_count(), 0, "fireworks are going off")
	var rotated: bool = false
	for view: Node in column.find_children("*", "SequenceEntryView", true, false):
		rotated = rotated or absf((view as Control).rotation) > 0.0
	assert_true(rotated, "the cards wobble")
	column.clear()
	assert_eq(juice.tier, SequenceJuice.Tier.NONE, "a cleared sequence calms down")
	assert_false(juice.is_glowing())
	assert_false(juice.is_burning())


func test_cards_stop_shaking_when_the_sequence_shrinks() -> void:
	var column: SequenceColumn = _column()
	var entries: Array[SequenceEntry] = _entries(8)
	for entry: SequenceEntry in entries:
		column.add_entry(entry)
	await wait_process_frames(3)
	for i: int in range(3, 8):
		column.remove_entry(entries[i])
	assert_eq(column.get_juice().tier, SequenceJuice.Tier.GLOW, "3 cards left: glow only")
	await wait_process_frames(2)
	for view: Node in column.find_children("*", "SequenceEntryView", true, false):
		assert_eq((view as Control).rotation, 0.0, "the remaining cards stand straight again")


func test_two_columns_do_not_share_their_glow() -> void:
	var a: SequenceColumn = _column()
	var b: SequenceColumn = _column()
	for entry: SequenceEntry in _entries(7):
		a.add_entry(entry)
	var glow_a: Material = a.get_juice().get_node("%Glow").material
	var glow_b: Material = b.get_juice().get_node("%Glow").material
	assert_ne(glow_a, glow_b, "each column owns its glow material")


func test_sounds_by_card_kind_and_enemy_intent() -> void:
	var witch: Combatant = Combatant.make_witch(10, 10)
	var cases: Dictionary = {CardData.Kind.ATTACK: CombatSfx.Sound.ATTACK, CardData.Kind.DEFENSE: CombatSfx.Sound.BLOCK, CardData.Kind.UTILITY: CombatSfx.Sound.UTILITY}
	for kind: CardData.Kind in cases:
		var ev := CombatEvent.make(CombatEvent.Type.ACTIVATION)
		ev.entry = SequenceEntry.of_card(K.card(1, [], 1, Targeting.Rule.OPPONENT_FRONT, "", kind), witch)
		assert_eq(CombatSfx.sound_for(ev), cases[kind])
	var intents: Dictionary = {EnemyActionData.Intent.ATTACK: CombatSfx.Sound.ATTACK, EnemyActionData.Intent.DEFEND: CombatSfx.Sound.BLOCK,
		EnemyActionData.Intent.BUFF: CombatSfx.Sound.UTILITY, EnemyActionData.Intent.HEAL: CombatSfx.Sound.UTILITY}
	for intent: EnemyActionData.Intent in intents:
		var act: EnemyActionData = K.action([])
		act.intent = intent
		var ev2 := CombatEvent.make(CombatEvent.Type.ACTIVATION)
		ev2.action = act
		assert_eq(CombatSfx.sound_for(ev2), intents[intent])


func test_sfx_data_has_every_sound() -> void:
	var sounds: CombatSfxSet = load("res://data/combat/combat_sfx.tres") as CombatSfxSet
	assert_not_null(sounds)
	for stream: AudioStream in [sounds.attack, sounds.block, sounds.utility]:
		assert_not_null(stream)
		assert_between(stream.get_length(), 0.1, 1.0, "short sfx")
	assert_ne(AudioServer.get_bus_index(&"SFX"), -1, "SFX bus from default_bus_layout.tres")


func test_playing_a_card_sounds_each_activation_of_the_replay() -> void:
	var deck: Array[CardData] = []
	for i: int in 5:
		deck.append(K.card(0, [K.dmg(1)], 1, Targeting.Rule.OPPONENT_FRONT, "Hit%d" % i, CardData.Kind.ATTACK))
	var scene: CombatScene = await route(&"combat", D.payload(D.request(deck, [K.enemy(99)], 40, 2), false)) as CombatScene
	scene.beat_seconds = 0.01
	await scene.wait_until_idle()
	var sfx: CombatSfx = scene.get_sfx()
	sfx.history.clear()
	scene.play_hand_card(0)
	await scene.wait_until_idle()
	scene.play_hand_card(0)
	await scene.wait_until_idle()
	assert_eq(sfx.history, [CombatSfx.Sound.ATTACK, CombatSfx.Sound.ATTACK, CombatSfx.Sound.ATTACK], "1 then 2 activations")
	assert_eq(scene.get_sequence_column().get_juice().tier, SequenceJuice.Tier.GLOW, "two cards glow in the real scene")
