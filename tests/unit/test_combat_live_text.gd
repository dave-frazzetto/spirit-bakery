extends GutTest
## Live card text (SDD 6 FR-13): damage cards show the numbers of the fight right now. Fixtures from the test kit; the
## expected numbers are derived from the fixture values.

const K = preload("res://tests/support/combat_test_kit.gd")
const C = CardEffect.Counter


func _info(moonlight: int, enemies: int, position: int) -> Dictionary:
	return {"moonlight": moonlight, "living_enemies": enemies, "position": position}


func test_moonlight_multiplier_text_follows_moonlight() -> void:
	var base: int = 1
	var card: CardData = K.card(1, [K.mult_dmg(base, C.MOONLIGHT)])
	for m: int in [0, 3, 5]:
		var value: int = (base + m) * m
		assert_string_contains(card.get_live_rules_text(_info(m, 1, 1)), "Deal %d damage" % value)
	assert_string_contains(card.get_live_formula(_info(3, 1, 1)), "= %d" % ((base + 3) * 3))


func test_living_enemies_multiplier() -> void:
	var card: CardData = K.card(2, [K.mult_dmg(8, C.LIVING_ENEMY)])
	for n: int in [1, 3]:
		assert_string_contains(card.get_live_rules_text(_info(2, n, 1)), "Deal %d damage" % ((8 + 2) * n))
	assert_string_contains(card.get_live_formula(_info(2, 3, 1)), "3 enemies")


func test_multi_hit_follows_position() -> void:
	var card: CardData = K.card(1, [K.multi_hit(4, C.SEQUENCE_POSITION)])
	var text: String = card.get_live_rules_text(_info(0, 1, 3))
	assert_string_contains(text, "Deal 4 damage 4 times")
	assert_string_contains(card.get_live_rules_text(_info(0, 1, 1)), "2 times")


func test_doubling_card_shows_first_resolution() -> void:
	var card: CardData = K.card(1, [K.mult_dmg(2, C.MOONLIGHT, true)])
	assert_string_contains(card.get_live_rules_text(_info(3, 1, 1)), "Deal %d damage" % ((2 + 3) * 3))


func test_sweep_card_text_is_live_and_names_every_enemy() -> void:
	var base: int = 1
	var card: CardData = K.card(3, [K.mult_dmg(base, C.MOONLIGHT)])
	card.sweep = true
	var m: int = 4
	var live: String = card.get_live_rules_text(_info(m, 3, 1))
	assert_string_contains(live, "Deal %d damage" % ((base + m) * m))
	assert_string_contains(live, "every enemy")
	assert_string_contains(card.get_rules_text(), "every enemy")
	var front: CardData = K.card(1, [K.dmg(4)])
	assert_false(front.get_rules_text().contains("enemy"), "front-targeted cards keep the short text")


## Rule: a block card shows the live block (base + the witch's Moonlight); without Moonlight it keeps its normal text.
func test_block_card_shows_live_block_with_moonlight() -> void:
	var card: CardData = K.card(1, [K.blk(5)])
	assert_eq(card.get_live_rules_text(_info(0, 2, 2)), card.get_rules_text())
	assert_eq(card.get_live_formula(_info(0, 2, 2)), "")
	assert_eq(card.get_live_rules_text(_info(4, 2, 2)), "Gain %d block" % (5 + 4))
	assert_eq(card.get_live_formula(_info(4, 2, 2)), "5 + 4 Moonlight = %d" % (5 + 4))


func test_plain_damage_has_no_formula_without_moonlight() -> void:
	var card: CardData = K.card(1, [K.dmg(4)])
	assert_eq(card.get_live_formula(_info(0, 1, 1)), "")
	assert_string_contains(card.get_live_formula(_info(2, 1, 1)), "= 6")


func test_engine_live_info_counts_position_and_enemies() -> void:
	var first: CardData = K.card(1, [K.dmg(1)])
	var next: CardData = K.card(2, [K.dmg(1)])
	var breaking: CardData = K.card(5, [K.dmg(1)])
	var e: CombatEngine = K.engine([K.enemy(100), K.enemy(100)], [first, next, breaking])
	e.mana = 99
	assert_eq(e.live_info(next).position, 1, "empty sequence: first")
	assert_eq(e.live_info(next).living_enemies, 2)
	e.play_card(0)
	assert_eq(e.live_info(next).position, 2, "it would link after one entry")
	assert_eq(e.live_info(breaking).position, 1, "a breaking play restarts the sequence")
