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


func test_sounds_by_card_kind_and_enemy_intent() -> void:
	var witch: Combatant = Combatant.make_witch(10, 10)
	var cases: Dictionary = {CardData.Kind.ATTACK: CombatSfx.Sound.ATTACK, CardData.Kind.DEFENSE: CombatSfx.Sound.BLOCK, CardData.Kind.UTILITY: CombatSfx.Sound.UTILITY}
	for kind: CardData.Kind in cases:
		var ev := CombatEvent.make(CombatEvent.Type.ACTIVATION)
		ev.entry = SequenceEntry.of_card(K.card(1, [], Targeting.Rule.OPPONENT_FRONT, "", kind), witch)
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
