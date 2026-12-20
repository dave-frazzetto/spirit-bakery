extends GutTest
## KeywordGlossary matching: hyphenated and multi-word keywords, live-text entries.


func _entry(word: String) -> KeywordEntry:
	var e := KeywordEntry.new()
	e.keyword = word
	e.description = "About " + word
	return e


func _glossary() -> KeywordGlossary:
	var g := KeywordGlossary.new()
	g.entries = [_entry("Moon-phase"), _entry("Fits anywhere"), _entry("Frail")] as Array[KeywordEntry]
	return g


func test_hyphenated_and_multiword_keywords_match_in_card_text() -> void:
	var card := CardData.new()
	card.moon_phase = true
	card.moon_phase_cost = 2
	card.fits_anywhere = true
	var words: PackedStringArray = []
	for entry: KeywordEntry in _glossary().entries_for(card):
		words.append(entry.keyword)
	assert_eq(words, PackedStringArray(["Moon-phase", "Fits anywhere"]))


func test_live_info_adds_the_formula_entry_first() -> void:
	var card := CardData.new()
	var hit := DamageEffect.new()
	hit.amount = 4
	hit.multiplier = CardEffect.Counter.LIVING_ENEMY
	card.effects = [hit] as Array[CardEffect]
	var info: Dictionary = {"moonlight": 3, "living_enemies": 3, "position": 1}
	var entries: Array[KeywordEntry] = _glossary().entries_for(card, info)
	assert_eq(entries.size(), 1)
	assert_string_contains(entries[0].description, "= %d" % (hit.amount * 3))
	var plain := CardData.new()
	var plain_hit := DamageEffect.new()
	plain_hit.amount = 4
	plain.effects = [plain_hit] as Array[CardEffect]
	assert_eq(_glossary().entries_for(plain, info).size(), 0, "a plain hit has nothing to explain, whatever the Moonlight")
