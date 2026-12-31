extends GutTest
## GrimoireQuery: filters, search and sort over in-memory cards; load_cards finds every card in a folder.

const K = preload("res://tests/support/combat_test_kit.gd")


func _card(card_name: String, cost: int, school: CardData.School = CardData.School.NONE,
		kind: CardData.Kind = CardData.Kind.ATTACK, rarity: CardData.Rarity = CardData.Rarity.COMMON,
		rules: String = "") -> CardData:
	var c := CardData.new()
	c.display_name = card_name
	c.cost = cost
	c.school = school
	c.kind = kind
	c.rarity = rarity
	c.rules_text = rules
	# The kind filter reads what a card does, like its symbol.
	match kind:
		CardData.Kind.ATTACK:
			c.effects = [K.dmg(1)] as Array[CardEffect]
		CardData.Kind.DEFENSE:
			c.target_rule = Targeting.Rule.SELF
			c.effects = [K.blk(1)] as Array[CardEffect]
	return c


func _names(cards: Array[CardData]) -> Array[String]:
	var out: Array[String] = []
	for c: CardData in cards:
		out.append(c.display_name)
	return out


func _deck() -> Array[CardData]:
	return [
		_card("Bravo", 2, CardData.School.DREAMS, CardData.Kind.ATTACK, CardData.Rarity.RARE, "Sleep"),
		_card("alpha", 1, CardData.School.NONE, CardData.Kind.UTILITY, CardData.Rarity.COMMON, "Draw 1"),
		_card("Charlie", 1, CardData.School.NONE, CardData.Kind.DEFENSE, CardData.Rarity.UNCOMMON, "Block 3"),
	]


func test_default_query_shows_every_card_by_cost_then_name() -> void:
	var q := GrimoireQuery.new()
	assert_eq(_names(q.apply(_deck())), ["alpha", "Charlie", "Bravo"] as Array[String])


func test_filters_combine() -> void:
	var q := GrimoireQuery.new()
	q.kind = CardKindPalette.Role.DEFENSE
	assert_eq(_names(q.apply(_deck())), ["Charlie"] as Array[String])
	q.kind = GrimoireQuery.ANY
	q.school = CardData.School.DREAMS
	q.rarity = CardData.Rarity.COMMON
	assert_true(q.apply(_deck()).is_empty(), "school and rarity must both match")


func test_search_looks_in_name_and_rules_case_insensitive() -> void:
	var q := GrimoireQuery.new()
	q.text = "  SLEEP "
	assert_eq(_names(q.apply(_deck())), ["Bravo"] as Array[String])
	q.text = "ALPH"
	assert_eq(_names(q.apply(_deck())), ["alpha"] as Array[String])


func test_sort_by_name_and_rarity() -> void:
	var q := GrimoireQuery.new()
	q.sort = GrimoireQuery.Sort.NAME
	assert_eq(_names(q.apply(_deck())), ["alpha", "Bravo", "Charlie"] as Array[String])
	q.sort = GrimoireQuery.Sort.RARITY
	assert_eq(_names(q.apply(_deck())), ["alpha", "Charlie", "Bravo"] as Array[String])


func test_load_cards_finds_every_plain_card_file() -> void:
	var dir := "res://data/cards"
	var cards: Array[CardData] = GrimoireQuery.load_cards(dir)
	assert_gt(cards.size(), 0)
	for card: CardData in cards:
		assert_true(card.resource_path.begins_with(dir + "/"), "%s is a card file of the folder" % card.display_name)
		assert_false(card.token or card.hexed or card.hidden, "%s is a plain, visible card" % card.display_name)


## Hidden cards (the prologue deck's plain copies) are never listed, like tokens and hexed cards. A fixture folder.
func test_load_cards_skips_hidden_tokens_and_hexed_cards() -> void:
	var dir := "user://grimoire_scan_test"
	DirAccess.make_dir_recursive_absolute(dir)
	for key: String in ["plain", "hidden", "token", "hexed"]:
		var card := CardData.new()
		card.display_name = key
		card.hidden = key == "hidden"
		card.token = key == "token"
		card.hexed = key == "hexed"
		assert_eq(ResourceSaver.save(card, dir + "/" + key + ".tres"), OK)
	var names: Array[String] = []
	for card: CardData in GrimoireQuery.load_cards(dir):
		names.append(card.display_name)
	assert_eq(names, ["plain"] as Array[String])
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + "/" + f)
	DirAccess.remove_absolute(dir)
