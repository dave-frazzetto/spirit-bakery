extends GutTest
## Enemy intent forecast (SDD 6 FR-30): one part per effect with the engine's own final numbers, the intent
## fallback, the tooltip, and the IntentIconSet lookup. Fixtures from combat_test_kit.gd, never data values.

const K = preload("res://tests/support/combat_test_kit.gd")
const R = Targeting.Rule


func _engine_with(action: EnemyActionData) -> CombatEngine:
	return K.engine([K.enemy(30, [action])])


func test_one_part_per_effect_in_order() -> void:
	var spore: CardData = K.card(0, [], R.SELF, "Spore")
	var swell := GainAttackBonusEffect.new()
	swell.amount = 2
	var action: EnemyActionData = K.action([K.dmg(5), K.blk(4), K.status_fx(1, 2, R.OPPONENT_FRONT),
		swell, K.spores(spore, 3)])
	var e: CombatEngine = _engine_with(action)
	var parts: Array[IntentForecast.Part] = IntentForecast.parts(e, e.enemies[0])
	assert_eq(parts.size(), 5, "one part per effect")
	assert_eq(parts[0].kind, IntentIconSet.ATTACK)
	assert_eq(parts[1].kind, IntentIconSet.BLOCK)
	assert_eq(parts[1].amount, 4, "block amount")
	assert_eq(parts[2].kind, &"test_up", "a status uses its id")
	assert_eq(parts[2].fallback_kind, IntentIconSet.DEBUFF, "on the witch: a debuff")
	assert_eq(parts[2].amount, 2, "its stacks")
	assert_eq(parts[3].kind, IntentIconSet.BUFF, "an attack bonus is a buff")
	assert_eq(parts[3].amount, 2, "the attack bonus it gains")
	assert_eq(parts[4].kind, IntentIconSet.SPORES)
	assert_eq(parts[4].amount, 3, "spore count")
	for part: IntentForecast.Part in parts:
		assert_false(part.text.is_empty(), "every part carries its rules text")


func test_attack_numbers_come_from_the_engine() -> void:
	var hit_a: DamageEffect = K.dmg(5)
	var hit_b: DamageEffect = K.dmg(3)
	var e: CombatEngine = _engine_with(K.action([hit_a, hit_b]))
	var foe: Combatant = e.enemies[0]
	var before: Array[IntentForecast.Part] = IntentForecast.parts(e, foe)
	assert_eq(before[0].amount, e.intent_hit_damage(foe, hit_a))
	foe.attack_bonus += 2
	var after: Array[IntentForecast.Part] = IntentForecast.parts(e, foe)
	assert_eq(after[0].amount, before[0].amount + 2, "the enemy's attack bonus raises the number")
	assert_eq(after[0].amount, e.intent_hit_damage(foe, hit_a))
	assert_eq(after[0].amount + after[1].amount, e.intent_damage(foe), "attack parts sum to the intent damage")


func test_action_without_effects_falls_back_to_its_intent() -> void:
	var action: EnemyActionData = K.action([])
	action.intent = EnemyActionData.Intent.DEFEND
	var e: CombatEngine = _engine_with(action)
	var parts: Array[IntentForecast.Part] = IntentForecast.parts(e, e.enemies[0])
	assert_eq(parts.size(), 1)
	assert_eq(parts[0].kind, IntentIconSet.BLOCK)
	assert_eq(parts[0].amount, -1, "no number")


func test_tooltip() -> void:
	var action: EnemyActionData = K.action([], R.OPPONENT_FRONT, "Brace")
	assert_eq(IntentForecast.tooltip(action), "Next turn: Brace", "no trailing separator without rules text")
	action.description = "Hold still"
	assert_eq(IntentForecast.tooltip(action), "Next turn: Brace: Hold still")
	assert_eq(IntentForecast.tooltip(null), "")


func test_icon_set_lookup_order() -> void:
	var tex_a := ImageTexture.new()
	var tex_b := ImageTexture.new()
	var icons := IntentIconSet.new()
	icons.textures = {&"attack": tex_a, &"debuff": tex_b, &"weak": null}
	icons.placeholder_colors = {&"debuff": Color.PURPLE}
	assert_eq(icons.texture_for(&"attack"), tex_a, "own kind")
	assert_eq(icons.texture_for(&"weak", &"debuff"), tex_b, "a missing texture uses the fallback kind")
	assert_null(icons.texture_for(&"block"), "nothing: null (placeholder)")
	assert_eq(icons.color_for(&"weak", &"debuff", Color.WHITE), Color.PURPLE, "colour from the fallback kind")
	assert_eq(icons.color_for(&"heal", &"", Color.WHITE), Color.WHITE, "default colour")


func test_data_icon_set_loads() -> void:
	assert_true(load("res://data/combat/intent_icon_set.tres") is IntentIconSet)
