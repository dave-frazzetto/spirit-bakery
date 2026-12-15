class_name CardHexes
extends RefCounted
## Hexed cards (PRD hexed-cards): the owner permanently hexes ONE copy at a time of a deck card at the cauldron's
## Hexes page. Hex number n costs [member HexSettings.base_price] + [member HexSettings.price_step] * (n - 1) Obols,
## n being the hexed copies already in the deck plus one; no refund. A hexed card is its own file in
## data/cards/hexed/ ([member CardData.hexed_of] is its base card's id), so a hexed copy saves as that path. Node-free:
## the queries take their inputs, [method hex_copy] and the debug toggles change [member GameState.deck].

const HEXED_DIR := "res://data/cards/hexed"

## Tests inject the hexed cards here (null reads the designer folder).
static var hexed_cards_override: Array[CardData] = []
static var _by_base_id: Dictionary[StringName, CardData] = {}
static var _loaded: bool = false


## The id (file name) a base card is known by in [member CardData.hexed_of] ("" for a card with no file).
static func card_id(card: CardData) -> StringName:
	if card == null or card.resource_path.is_empty():
		return &""
	return StringName(card.resource_path.get_file().get_basename())


## The hexed version of [param card], or null (a card with no hexed version, a hexed card, a token, a merged card).
static func hexed_version(card: CardData) -> CardData:
	if card == null or card.hexed or card.token:
		return null
	var id: StringName = card_id(card)
	if id == &"":
		return null
	_ensure_loaded()
	return _by_base_id.get(id, null)


## The base card behind a hexed card, or null.
static func base_of(card: CardData) -> CardData:
	if card == null or not card.hexed or card.hexed_of == &"":
		return null
	var path: String = "res://data/cards".path_join(String(card.hexed_of) + ".tres")
	return load(path) as CardData if ResourceLoader.exists(path) else null


## Whether [param card] has a hexed version to be upgraded into.
static func is_hexable(card: CardData) -> bool:
	return hexed_version(card) != null


## How many hexed copies [param deck] holds.
static func hexed_count(deck: Array[CardData]) -> int:
	var count: int = 0
	for card: CardData in deck:
		if card != null and card.hexed:
			count += 1
	return count


## The Obols the next hex of [param deck] costs.
static func next_price(deck: Array[CardData]) -> int:
	return HexSettings.get_default().price_after(hexed_count(deck))


## The index of the first copy of [param card] in [param deck] that is not hexed yet (-1 when there is none): the copy
## a hex of that card replaces.
static func first_copy_index(deck: Array[CardData], card: CardData) -> int:
	return deck.find(card)


## Why copy [param index] of [param deck] cannot be hexed with [param obols] ("" when it can).
static func block_reason(deck: Array[CardData], index: int, obols: int) -> String:
	if index < 0 or index >= deck.size() or deck[index] == null:
		return "No card chosen."
	var card: CardData = deck[index]
	if card.hexed:
		return "Already hexed."
	if hexed_version(card) == null:
		return "This card cannot be hexed yet."
	var price: int = next_price(deck)
	if obols < price:
		return "You need %d more Obols." % (price - obols)
	return ""


## Hexes copy [param index] of [member GameState.deck] for the next price: spends the Obols and swaps the copy for its
## hexed version in place. False (nothing changes) when [method block_reason] is not empty.
static func hex_copy(index: int) -> bool:
	if not block_reason(GameState.deck, index, GameState.obols).is_empty():
		return false
	var price: int = next_price(GameState.deck)
	var hexed: CardData = hexed_version(GameState.deck[index])
	GameState.add_obols(-price)
	GameState.deck[index] = hexed
	EventBus.deck_changed.emit()
	return true


## The other version of [param card] for the debug toggle: its hexed version, or its base card when it is hexed (null
## when it has none).
static func flipped(card: CardData) -> CardData:
	if card == null:
		return null
	return base_of(card) if card.hexed else hexed_version(card)


## Debug: hexes or unhexes copy [param index] of [member GameState.deck] for free. False when the card has no other
## version or is already in that state.
static func debug_set_hexed(index: int, hexed: bool) -> bool:
	if index < 0 or index >= GameState.deck.size() or GameState.deck[index] == null:
		return false
	var card: CardData = GameState.deck[index]
	var replacement: CardData = flipped(card)
	if card.hexed == hexed or replacement == null:
		return false
	GameState.deck[index] = replacement
	EventBus.deck_changed.emit()
	return true


## Forgets the scanned hexed cards (tests).
static func reset_cache() -> void:
	_by_base_id.clear()
	_loaded = false


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var cards: Array[CardData] = hexed_cards_override.duplicate()
	if cards.is_empty():
		for file: String in ResourceLoader.list_directory(HEXED_DIR):
			if file.ends_with(".tres"):
				var card: CardData = load(HEXED_DIR.path_join(file)) as CardData
				if card != null:
					cards.append(card)
	for card: CardData in cards:
		if card.hexed and card.hexed_of != &"":
			_by_base_id[card.hexed_of] = card
