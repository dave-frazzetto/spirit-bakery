extends GutTest
## Hexed cards (PRD hexed-cards): the price of a hex, which copy a hex replaces, the hexed data is well formed and
## hexed cards stay out of every offer. The real cards are found by scanning data/cards (nothing pinned to numbers).

const CARDS_DIR := "res://data/cards"
const HEXED_DIR := "res://data/cards/hexed"

var _saved_deck: Array[CardData] = []
var _saved_obols: int = 0
var _hexable: Array[CardData] = []


func before_each() -> void:
	_saved_deck = GameState.deck.duplicate()
	_saved_obols = GameState.obols
	CardHexes.reset_cache()
	_hexable.clear()
	for file: String in ResourceLoader.list_directory(CARDS_DIR):
		if file.ends_with(".tres"):
			var card: CardData = load(CARDS_DIR.path_join(file)) as CardData
			if card != null and CardHexes.is_hexable(card):
				_hexable.append(card)


func after_each() -> void:
	GameState.deck = _saved_deck
	GameState.obols = _saved_obols
	CardHexes.reset_cache()


func _hexed_cards() -> Array[CardData]:
	var out: Array[CardData] = []
	for file: String in ResourceLoader.list_directory(HEXED_DIR):
		if file.ends_with(".tres"):
			out.append(load(HEXED_DIR.path_join(file)) as CardData)
	return out


func test_the_data_has_hexable_cards() -> void:
	assert_gt(_hexable.size(), 0)


## Invariants of every hexed file: flagged, in the hexed folder, a real base card with the same name, cost and kind, never a token.
func test_every_hexed_card_is_well_formed() -> void:
	for hexed: CardData in _hexed_cards():
		var label: String = hexed.resource_path
		assert_true(hexed.hexed, "%s is flagged hexed" % label)
		assert_false(hexed.token, "%s is no token" % label)
		var base: CardData = CardHexes.base_of(hexed)
		assert_not_null(base, "%s has a base card" % label)
		if base == null:
			continue
		assert_false(base.hexed)
		assert_eq(hexed.display_name, base.display_name, "%s keeps the name" % label)
		# No cost check: a hex may change the cost (the owner made hexed Daydreaming free, commit 78ffbd5).
		assert_eq(hexed.kind, base.kind)
		assert_eq(CardHexes.hexed_version(base), hexed, "the base finds its hexed card")


## Owner's rule: only the cards of the starter deck have a hexed version.
func test_only_starter_cards_have_a_hexed_version() -> void:
	var starter: DeckData = load("res://data/decks/starter.tres") as DeckData
	for hexed: CardData in _hexed_cards():
		assert_true(starter.cards.has(CardHexes.base_of(hexed)), "%s is not in the starter deck" % hexed.resource_path)


## A save may name a hexed card that was deleted since: it comes back as the plain card, other lost cards still fail.
func test_a_deleted_hexed_card_loads_as_its_plain_card() -> void:
	var gone: String = ""
	for file: String in ResourceLoader.list_directory(CARDS_DIR):
		if file.ends_with(".tres") and not ResourceLoader.exists(HEXED_DIR.path_join(file.get_basename() + "_hexed.tres")):
			gone = file.get_basename()
			break
	var path: String = HEXED_DIR.path_join(gone + "_hexed.tres")
	assert_eq(CardRefs.plain_if_gone(path), CARDS_DIR.path_join(gone + ".tres"))
	assert_eq(CardRefs.decode(path), load(CARDS_DIR.path_join(gone + ".tres")))
	assert_null(CardRefs.decode(HEXED_DIR.path_join("no_such_card_hexed.tres")))
	for hexed: CardData in _hexed_cards():
		assert_eq(CardRefs.plain_if_gone(hexed.resource_path), hexed.resource_path)


func test_the_price_grows_by_the_step_with_every_hexed_copy() -> void:
	var settings: HexSettings = HexSettings.get_default()
	var base: CardData = _hexable[0]
	var hexed: CardData = CardHexes.hexed_version(base)
	var deck: Array[CardData] = [base, base, base]
	assert_eq(CardHexes.next_price(deck), settings.base_price, "the first hex costs the base price")
	deck[0] = hexed
	assert_eq(CardHexes.next_price(deck), settings.base_price + settings.price_step)
	deck[1] = hexed
	assert_eq(CardHexes.next_price(deck), settings.base_price + 2 * settings.price_step)
	assert_eq(CardHexes.hexed_count(deck), 2)


func test_a_hex_replaces_only_the_picked_copy_and_spends_the_price() -> void:
	var base: CardData = _hexable[0]
	var hexed: CardData = CardHexes.hexed_version(base)
	var price: int = HexSettings.get_default().base_price
	GameState.deck = [base, base, base]
	GameState.obols = price + 7
	assert_true(CardHexes.hex_copy(1))
	assert_eq(GameState.deck, [base, hexed, base] as Array[CardData], "only copy 1 is hexed, in place")
	assert_eq(GameState.obols, 7, "the price was spent")
	assert_eq(CardHexes.next_price(GameState.deck), HexSettings.get_default().price_after(1))


func test_a_hex_is_refused_without_the_obols_or_on_a_hexed_copy() -> void:
	var base: CardData = _hexable[0]
	var hexed: CardData = CardHexes.hexed_version(base)
	GameState.deck = [base, hexed]
	GameState.obols = 0
	assert_ne(CardHexes.block_reason(GameState.deck, 0, 0), "", "too poor")
	assert_false(CardHexes.hex_copy(0))
	assert_eq(GameState.deck[0], base, "nothing changed")
	GameState.obols = 9999
	assert_ne(CardHexes.block_reason(GameState.deck, 1, 9999), "", "already hexed")
	assert_false(CardHexes.hex_copy(1))
	assert_eq(GameState.obols, 9999, "no Obols were spent")
	assert_false(CardHexes.hex_copy(5), "no such copy")
	assert_eq(CardHexes.block_reason(GameState.deck, 0, 9999), "")


func test_a_card_without_a_hexed_version_cannot_be_hexed() -> void:
	var plain: CardData = CardData.new()
	GameState.deck = [plain]
	assert_null(CardHexes.hexed_version(plain))
	assert_ne(CardHexes.block_reason(GameState.deck, 0, 9999), "")


func test_debug_toggle_flips_one_copy_for_free() -> void:
	var base: CardData = _hexable[0]
	GameState.deck = [base, base]
	GameState.obols = 0
	assert_true(CardHexes.debug_set_hexed(0, true))
	assert_true(GameState.deck[0].hexed)
	assert_eq(GameState.deck[1], base)
	assert_eq(GameState.obols, 0)
	assert_false(CardHexes.debug_set_hexed(0, true), "already hexed")
	assert_true(CardHexes.debug_set_hexed(0, false))
	assert_eq(GameState.deck[0], base, "back to the base card")


func test_book_groups_copies_of_a_card_with_the_hexed_ones_last() -> void:
	var a: CardData = _hexable[0]
	var hexed_a: CardData = CardHexes.hexed_version(a)
	var other: CardData = _hexable[1] if _hexable.size() > 1 else a
	if other == a:
		pending("one hexable card only")
		return
	var deck: Array[CardData] = [hexed_a, other, a, a]
	var order: Array[int] = HexesBook.display_order(deck)
	assert_eq(order, [2, 3, 0, 1] as Array[int], "copies of the first card (plain, then hexed), then the next card")


func test_hexed_cards_are_never_offered() -> void:
	var pool := RewardPool.new()
	var cards: Array[CardData] = []
	for i: int in 4:
		cards.append(DungeonTestSupport.make_card("Card %d" % i))
	var hexed: CardData = DungeonTestSupport.make_card("Hexed")
	hexed.hexed = true
	cards.append(hexed)
	pool.cards = cards
	var generator := RewardGenerator.new(pool)
	for s: int in 40:
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		assert_does_not_have(generator.generate_offer(1, rng, 5), hexed)


func test_hexed_cards_stay_out_of_the_card_lists() -> void:
	for card: CardData in GrimoireQuery.load_cards(CARDS_DIR):
		assert_false(card.hexed, "%s is not in the Grimoire list" % card.display_name)
	for card: CardData in (load("res://features/debug_menu/debug_menu.gd") as GDScript).call("load_cards", CARDS_DIR):
		assert_false(card.hexed)
