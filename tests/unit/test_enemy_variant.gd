extends GutTest
## Rarer versions of a monster ([EnemyVariantData]): what [method EnemyVariantData.resolved] changes, what it leaves, and
## that the base is never written to. On monsters built here.

const K := preload("res://tests/support/combat_test_kit.gd")
const R = Targeting.Rule


## health 150%, damage 200%, block 50%.
func _variant(base: EnemyData) -> EnemyVariantData:
	var variant := EnemyVariantData.new()
	variant.base = base
	variant.display_name = "Silver Foe"
	variant.placeholder_color = Color.SILVER
	variant.size = 1.5
	variant.health_percent = 150
	variant.damage_percent = 200
	variant.block_percent = 50
	variant.drop_ingredient = IngredientData.new()
	variant.drop_ingredient.id = &"silver"
	variant.drop_amount = 2
	return variant


func _damage(action: EnemyActionData, index: int = 0) -> int:
	return (action.effects[index] as DamageEffect).amount


func test_numbers_are_scaled_rounded_and_stay_at_least_one() -> void:
	assert_eq(CardEffect.scaled(5, 130), 7, "6.5 rounds up")
	assert_eq(CardEffect.scaled(1, 10), 1, "never down to nothing")
	assert_eq(CardEffect.scaled(0, 300), 0, "nothing stays nothing")


func test_a_variant_is_its_base_with_its_own_looks_strength_and_drop() -> void:
	var hit: DamageEffect = K.dmg(3)
	hit.bonus_amount = 2
	hit.instead = 4
	hit.max_total = 10
	var base: EnemyData = K.enemy(11, [K.action([hit, K.blk(8)])])
	base.sprite_scale = 2.0
	base.shield_charges = 2
	base.immune_to = [&"sleep"] as Array[StringName]
	var foe: EnemyData = _variant(base).resolved()
	assert_eq([foe.display_name, foe.placeholder_color, foe.sprite_scale], ["Silver Foe", Color.SILVER, 3.0])
	assert_eq(foe.max_health, 17, "16.5 rounds up")
	assert_eq([foe.drop_ingredient.id, foe.drop_amount], [&"silver", 2])
	var strong: DamageEffect = foe.actions[0].effects[0] as DamageEffect
	assert_eq([strong.amount, strong.bonus_amount, strong.instead, strong.max_total], [6, 4, 8, 20])
	assert_eq((foe.actions[0].effects[1] as BlockEffect).amount, 4)
	assert_eq([foe.shield_charges, foe.immune_to], [2, base.immune_to], "the rest is the base's")


func test_the_base_is_never_changed_and_the_variant_is_always_the_same_object() -> void:
	var base: EnemyData = K.enemy(10, [K.action([K.dmg(3), K.blk(8)])])
	base.on_death_effects = [K.dmg(5)] as Array[CardEffect]
	var action: EnemyActionData = base.actions[0]
	var variant: EnemyVariantData = _variant(base)
	var foe: EnemyData = variant.resolved()
	assert_same(variant.resolved(), foe)
	assert_eq([base.display_name, base.max_health, base.drop_ingredient], ["Foe", 10, null])
	assert_same(base.actions[0], action)
	assert_eq([_damage(action), (action.effects[1] as BlockEffect).amount], [3, 8])
	assert_eq((base.on_death_effects[0] as DamageEffect).amount, 5)


func test_every_loop_and_the_last_breath_are_stronger_and_one_action_is_one_copy() -> void:
	var twice: EnemyActionData = K.action([K.dmg(3)])
	var other: EnemyActionData = K.action([K.dmg(1), null])
	var base: EnemyData = K.enemy(10, [twice, other, twice])
	base.phase_two_actions = [twice] as Array[EnemyActionData]
	base.on_death_effects = [K.dmg(5)] as Array[CardEffect]
	var foe: EnemyData = _variant(base).resolved()
	assert_eq(foe.actions.size(), 3)
	assert_same(foe.actions[0], foe.actions[2])
	assert_same(foe.actions[0], foe.phase_two_actions[0])
	assert_eq([_damage(foe.actions[0]), _damage(foe.actions[1])], [6, 2])
	assert_null(foe.actions[1].effects[1], "an empty entry stays one")
	assert_eq((foe.on_death_effects[0] as DamageEffect).amount, 10)


func test_what_neither_hits_nor_blocks_is_the_base_s_own() -> void:
	var effects: Array[CardEffect] = [K.frail_fx(2), K.heal(4), K.shield_fx(1), K.attack_bonus_fx(1)]
	var foe: EnemyData = _variant(K.enemy(10, [K.action(effects)])).resolved()
	for i: int in effects.size():
		assert_same(foe.actions[0].effects[i], effects[i])


func test_a_fight_with_a_variant_uses_its_numbers() -> void:
	var foe: EnemyData = _variant(K.enemy(10, [K.action([K.dmg(3)])])).resolved()
	var fight: CombatEngine = K.engine([foe])
	assert_eq(fight.enemies[0].max_health, 15)
	assert_eq(fight.intent_damage(fight.enemies[0]), 6)
