extends GutTest
## The Active switch (ADR cards-have-an-active-switch): an inactive card never reaches players and its copies drop out of
## saved data. In-memory cards, plus throwaway card files in user:// where a saved path is needed ([method SaveReader.cards]
## reads only res:// refs, so it is covered through the shared rule and the merged-card test).

const DIR := "user://active_cards_test"


func after_each() -> void:
	if DirAccess.dir_exists_absolute(DIR):
		for f: String in DirAccess.get_files_at(DIR):
			DirAccess.remove_absolute(DIR + "/" + f)
		DirAccess.remove_absolute(DIR)


func _card(card_name: String, active: bool) -> CardData:
	var card := CardData.new()
	card.display_name = card_name
	card.active = active
	return card


func _saved(card_name: String, active: bool) -> String:
	DirAccess.make_dir_recursive_absolute(DIR)
	var path: String = DIR + "/" + card_name + ".tres"
	assert_eq(ResourceSaver.save(_card(card_name, active), path), OK)
	return path


func _names(cards: Array[CardData]) -> Array[String]:
	var out: Array[String] = []
	for card: CardData in cards:
		out.append(card.display_name)
	return out


func test_reward_pool_skips_inactive_cards_even_with_in_reward_pool_on() -> void:
	var pool := RewardPool.new()
	var off := _card("off", false)
	off.in_reward_pool = true
	pool.cards = [_card("on", true), off] as Array[CardData]
	assert_eq(_names(pool.available_cards()), ["on"] as Array[String])


func test_card_scan_skips_inactive_cards() -> void:
	_saved("on", true)
	_saved("off", false)
	assert_eq(_names(CardLibrary.load_cards(DIR)), ["on"] as Array[String])


func test_starting_cards_drop_inactive_cards() -> void:
	var deck := DeckData.new()
	deck.cards = [_card("a", true), _card("b", false), _card("c", true)] as Array[CardData]
	var config := NewGameConfig.new()
	config.starting_deck = deck
	assert_eq(_names(config.get_starting_cards()), ["a", "c"] as Array[String])


func test_merged_and_spored_cards_follow_their_sources() -> void:
	var on := _card("on", true)
	var off := _card("off", false)
	assert_true(CardMerger.merge(on, on).is_active(), "both halves active")
	assert_false(CardMerger.merge(on, off).is_active(), "one inactive half makes the cauldron card inactive")
	assert_false(CardMerger.merge(off, on).is_active())
	var spored := off.duplicate() as CardData
	spored.active = true
	spored.spored_from = off
	assert_false(spored.is_active(), "a spored copy follows its original")


## Every hexed card of the game follows its base card (an invariant, whatever the data says).
func test_hexed_cards_follow_their_base_card() -> void:
	var lone := _card("lone", false)
	lone.hexed = true
	assert_false(lone.is_active(), "its own switch still counts")
	for card: CardData in _hexed_files():
		var base: CardData = load("res://data/cards".path_join(String(card.hexed_of) + ".tres")) as CardData
		if base != null and card.active:
			assert_eq(card.is_active(), base.is_active(), "%s follows its base card" % card.display_name)


func _hexed_files() -> Array[CardData]:
	var out: Array[CardData] = []
	for file: String in ResourceLoader.list_directory(CardHexes.HEXED_DIR):
		var card: CardData = load(CardHexes.HEXED_DIR.path_join(file)) as CardData if file.ends_with(".tres") else null
		if card != null:
			out.append(card)
	return out


func test_save_reader_drops_inactive_cards_and_still_fails_on_missing_ones() -> void:
	var on: String = _saved("on", true)
	var off: String = _saved("off", false)
	var r := SaveReader.new({"deck": [on, off, on]})
	assert_eq(_names(r.deck("deck")), ["on", "on"] as Array[String])
	assert_eq(r.error, "", "an inactive card is no error")

	var missing := SaveReader.new({"deck": [on, DIR + "/gone.tres"]})
	missing.deck("deck")
	assert_ne(missing.error, "", "a card that is gone still fails")
