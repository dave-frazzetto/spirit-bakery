extends GutTest
## Combat content files match SDD 7.11 and every card/enemy plays without errors.

const R = Targeting.Rule

# file, name, rarity, cost, sacrifice, rules text
const CARDS: Array = [
	["pinch", "Pinch", CardData.Rarity.COMMON, 0, 1, "Deal 2 damage"],
	["flour_shield", "Flour Shield", CardData.Rarity.COMMON, 0, 1, "Gain 2 block"],
	["spirit_swipe", "Spirit Swipe", CardData.Rarity.COMMON, 2, 2, "Deal 5 damage"],
	["puffy_guard", "Puffy Guard", CardData.Rarity.COMMON, 1, 2, "Gain 4 block"],
	["warm_bun", "Warm Bun", CardData.Rarity.COMMON, 1, 1, "Heal 2"],
	["rummage", "Rummage", CardData.Rarity.COMMON, 1, 1, "Draw 1 card"],
	["sprinkle_sugar", "Sprinkle Sugar", CardData.Rarity.COMMON, 0, 1, "Gain 1 Sugar"],
	["sugar_rush", "Sugar Rush", CardData.Rarity.COMMON, 3, 2, "Deal 4 damage; spend 1 Sugar for +6"],
	["sticky_sweep", "Sticky Sweep", CardData.Rarity.COMMON, 1, 1, "Deal 4 damage. Gain 1 Sugar"],
	["iced_bulwark", "Iced Bulwark", CardData.Rarity.COMMON, 2, 2, "Gain 7 block"],
	["cinnamon_kick", "Cinnamon Kick", CardData.Rarity.COMMON, 1, 1, "Deal 3 damage. Draw 1 card"],
	["heart_tart", "Heart Tart", CardData.Rarity.MEDIUM, 2, 2, "Heal 5. Gain 3 block"],
	["caramel_snare", "Caramel Snare", CardData.Rarity.MEDIUM, 3, 2, "Deal 7 damage to the back enemy. Gain 1 Sugar"],
	["spirit_whisk", "Spirit Whisk", CardData.Rarity.COMMON, 0, 1, "Gain 2 Sugar. Draw 1 card"],
	["feast_of_sweets", "Feast of Sweets", CardData.Rarity.MEDIUM, 4, 3, "Deal 6 damage; spend all Sugar for +4 each"],
	["abyssal_eclair", "Abyssal Eclair", CardData.Rarity.RARE, 3, 2, "Deal 9 damage to the front enemy. Deal 5 damage to the next enemy"],
	["grandmothers_recipe", "Grandmother's Recipe", CardData.Rarity.RARE, 5, 3, "Deal 6 damage to all enemies. Gain 6 block. Draw 2 cards"],
	["dream_sugar_storm", "Dream Sugar Storm", CardData.Rarity.RARE, 4, 3, "Gain 3 Sugar. Deal 4 damage to all enemies; spend all Sugar for +4 each"],
	["obis_lullaby", "Obi's Lullaby", CardData.Rarity.RARE, 2, 2, "Gain 6 block. Heal 6. Draw 1 card"],
]


func test_all_nineteen_cards_match_the_sdd_table() -> void:
	assert_eq(CARDS.size(), 19)
	for row: Array in CARDS:
		var card: CardData = load("res://data/cards/%s.tres" % row[0]) as CardData
		assert_not_null(card, "%s loads" % row[0])
		if card == null:
			continue
		assert_eq(card.display_name, row[1])
		assert_eq(card.rarity, row[2], "%s rarity" % row[1])
		assert_eq(card.cost, row[3], "%s cost" % row[1])
		assert_eq(card.sacrifice_value, row[4], "%s sacrifice" % row[1])
		assert_eq(card.get_rules_text(), row[5], "%s text" % row[1])


func test_cards_directory_has_exactly_these_cards() -> void:
	var files: Array[String] = []
	for f: String in ResourceLoader.list_directory("res://data/cards"):
		if f.ends_with(".tres"):
			files.append(f)
	assert_eq(files.size(), CARDS.size())


func test_every_card_has_its_kind() -> void:
	var A := CardData.Kind.ATTACK
	var D := CardData.Kind.DEFENSE
	var U := CardData.Kind.UTILITY
	var expected: Dictionary[String, CardData.Kind] = {
		"abyssal_eclair": A, "caramel_snare": A, "cinnamon_kick": A, "dream_sugar_storm": A, "feast_of_sweets": A,
		"pinch": A, "spirit_swipe": A, "sticky_sweep": A, "sugar_rush": A,
		"flour_shield": D, "heart_tart": D, "iced_bulwark": D, "obis_lullaby": D, "puffy_guard": D, "warm_bun": D,
		"rummage": U, "spirit_whisk": U, "sprinkle_sugar": U, "grandmothers_recipe": U,
	}
	assert_eq(expected.size(), CARDS.size(), "every card file has an expected kind")
	for id: String in expected:
		var card: CardData = load("res://data/cards/%s.tres" % id) as CardData
		assert_eq(card.kind, expected[id], "%s kind" % id)


func test_starter_deck_is_the_fourteen_card_list() -> void:
	var config: NewGameConfig = load("res://data/new_game.tres") as NewGameConfig
	assert_eq(config.starting_deck.size(), 14)
	var counts: Dictionary[String, int] = {}
	for card: CardData in config.starting_deck:
		counts[card.display_name] = counts.get(card.display_name, 0) + 1
	assert_eq(counts, {"Pinch": 3, "Flour Shield": 3, "Spirit Swipe": 2, "Puffy Guard": 2, "Warm Bun": 1, "Rummage": 1, "Sprinkle Sugar": 1, "Sugar Rush": 1})


func test_encounter_order_and_enemy_loops() -> void:
	var enc: EncounterData = load("res://data/encounters/abyss_trio.tres") as EncounterData
	assert_eq(enc.enemies.size(), 3)
	var names: Array[String] = []
	for foe: EnemyData in enc.enemies:
		names.append(foe.display_name)
		assert_gt(foe.max_health, 0)
	assert_eq(names, ["Husk Guardian", "Thorn Imp", "Murmur Moth"])
	var loops: Array[Array] = []
	for foe: EnemyData in enc.enemies:
		var loop: Array[String] = []
		for action: EnemyActionData in foe.actions:
			loop.append(action.display_name)
		loops.append(loop)
	assert_eq(loops, [["Harden", "Slam"], ["Scratch", "Frenzy"], ["Mend", "Rally"]])


func test_enemy_numbers_match_the_balance_adr() -> void:
	# docs/adr/combat-and-run-balance-*: re-run the sims (tests/support/run_combat_sim.gd) before changing any of these.
	var enc: EncounterData = load("res://data/encounters/abyss_trio.tres") as EncounterData
	var husk: EnemyData = enc.enemies[0]
	var imp: EnemyData = enc.enemies[1]
	var moth: EnemyData = enc.enemies[2]
	assert_eq([husk.max_health, imp.max_health, moth.max_health], [18, 15, 9])
	assert_eq(_action_amounts(husk), [5, 5], "Harden block, Slam damage")
	assert_eq(_action_amounts(imp), [4, 7], "Scratch, Frenzy damage")
	assert_eq(_action_amounts(moth), [2, 0], "Mend block, Rally has no number")
	# Roles: Husk is the tank, Moth the frailest supporter, Imp the hard hitter.
	assert_gt(husk.max_health, imp.max_health)
	assert_gt(imp.max_health, moth.max_health)
	assert_gt(_action_amounts(imp)[1], _action_amounts(husk)[1])


func _action_amounts(foe: EnemyData) -> Array[int]:
	var out: Array[int] = []
	for action: EnemyActionData in foe.actions:
		var amount: int = 0
		for effect: CardEffect in action.effects:
			if effect is DamageEffect:
				amount += (effect as DamageEffect).amount
			elif effect is BlockEffect:
				amount += (effect as BlockEffect).amount
			elif effect is HealEffect:
				amount += (effect as HealEffect).amount
		out.append(amount)
	return out


func test_enemy_action_rules_text() -> void:
	var enc: EncounterData = load("res://data/encounters/abyss_trio.tres") as EncounterData
	var husk: EnemyData = enc.enemies[0]
	assert_true(husk.actions[0].get_rules_text().begins_with("Gain "))
	assert_eq(husk.actions[0].target_rule, R.SELF)
	var moth: EnemyData = enc.enemies[2]
	assert_eq(moth.actions[0].target_rule, R.ALLY_MOST_DAMAGED)
	assert_eq(moth.actions[1].target_rule, R.ALLY_ALL)
	assert_true(moth.actions[1].get_rules_text().begins_with("Rally"))


func test_rally_is_plus_two_damage_until_the_next_enemy_turn_is_over() -> void:
	var enc: EncounterData = load("res://data/encounters/abyss_trio.tres") as EncounterData
	var rally: ApplyStatusEffect = enc.enemies[2].actions[1].effects[0] as ApplyStatusEffect
	assert_eq(rally.status.duration, 2, "1 would wear off before any enemy attacks again (enemy actions do not replay)")
	assert_eq((rally.status as DamageUpStatus).bonus, 2)


func test_default_settings_file_loads() -> void:
	var settings: CombatSettings = load("res://data/combat/combat_settings.tres") as CombatSettings
	assert_not_null(settings)
	assert_eq(settings.hand_size, 5)
	assert_true(settings.auto_end_turn, "the turn ends by itself when nothing is playable")


func test_every_card_plays_cleanly_against_the_trio() -> void:
	var enc: EncounterData = load("res://data/encounters/abyss_trio.tres") as EncounterData
	for row: Array in CARDS:
		var card: CardData = load("res://data/cards/%s.tres" % row[0]) as CardData
		var deck: Array[CardData] = [card, card, card, card, card, card]
		var req := CombatRequest.new()
		req.encounter = enc
		req.deck = deck
		req.rng_seed = 4
		var e: CombatEngine = CombatEngine.from_request(req, CombatSettings.new())
		e.mana = 5
		e.play_card(0)
		assert_eq(e.sequence.entries.size(), 1, "%s entered the sequence" % row[1])
		assert_eq(e.hand.size() + e.draw_pile.size() + e.discard_pile.size(), 6, "no card lost or duplicated")
