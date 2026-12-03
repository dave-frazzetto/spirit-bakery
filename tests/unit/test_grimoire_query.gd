extends GutTest
## GrimoireQuery: filters, search and sort over in-memory cards; load_cards finds every card in a folder.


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
	return c


func _names(cards: Array[CardData]) -> Array[String]:
	var out: Array[String] = []
	for c: CardData in cards:
		out.append(c.display_name)
	return out


func _deck() -> Array[CardData]:
	return [
		_card("Bravo", 2, CardData.School.LULLABY, CardData.Kind.ATTACK, CardData.Rarity.RARE, "Sleep"),
		_card("alpha", 1, CardData.School.LUCID, CardData.Kind.UTILITY, CardData.Rarity.COMMON, "Draw 1"),
		_card("Charlie", 1, CardData.School.NONE, CardData.Kind.DEFENSE, CardData.Rarity.UNCOMMON, "Block 3"),
	]


func test_default_query_shows_every_card_by_cost_then_name() -> void:
	var q := GrimoireQuery.new()
	assert_eq(_names(q.apply(_deck())), ["alpha", "Charlie", "Bravo"] as Array[String])


func test_filters_combine() -> void:
	var q := GrimoireQuery.new()
	q.kind = CardData.Kind.DEFENSE
	assert_eq(_names(q.apply(_deck())), ["Charlie"] as Array[String])
	q.kind = GrimoireQuery.ANY
	q.school = CardData.School.LULLABY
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


func test_load_cards_finds_every_card_file() -> void:
	var dir := "res://data/cards"
	var expected: int = 0
	for file: String in ResourceLoader.list_directory(dir):
		if file.ends_with(".tres"):
			expected += 1
	var cards: Array[CardData] = GrimoireQuery.load_cards(dir)
	assert_gt(cards.size(), 0)
	assert_eq(cards.size(), expected)
