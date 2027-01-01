class_name CardRefs
extends RefCounted
## A card as saved data. A card with a resource path is saved as that path; a merged card (cauldron perk, no path) is
## a pure function of its two sources, so it is saved as the recipe `{"first": ref, "second": ref}` (refs nest: a merged
## card may be merged again). Node-free and static.
##
## A hexed card whose file is gone (only the starter deck's cards have one since 2027-01-01) loads as its plain card.
## Decoding is otherwise strict (null when anything is gone or malformed) and bounded, so a hand-edited file cannot make it loop
## or build an exponential card.

## Deepest merged-of-merged nesting accepted.
const MAX_DEPTH := 8
## Most refs (paths and recipes) one card may contain.
const MAX_REFS := 64
const CARDS_DIR := "res://data/cards"
const HEXED_SUFFIX := "_hexed.tres"


## The saved form of [param card]: its path, the merge recipe, or null when it cannot be saved. A fight-local spored
## copy is saved as the card it came from.
static func encode(card: CardData) -> Variant:
	return _encode(card, 0)


static func _encode(card: CardData, depth: int) -> Variant:
	if card == null or depth > MAX_DEPTH:
		return null
	if card.spored_from != null:
		return _encode(card.spored_from, depth + 1)
	if not card.resource_path.is_empty():
		return card.resource_path
	if card.merged_from.size() != 2:
		return null
	var first_ref: Variant = _encode(card.merged_from[0], depth + 1)
	var second_ref: Variant = _encode(card.merged_from[1], depth + 1)
	if first_ref == null or second_ref == null:
		return null
	return {"first": first_ref, "second": second_ref}


## The card behind a saved ref, or null (path gone, not a CardData, malformed recipe, too deep or too big).
static func decode(raw: Variant) -> CardData:
	var budget: Array[int] = [MAX_REFS]
	return _decode(raw, 0, budget)


static func _decode(raw: Variant, depth: int, budget: Array[int]) -> CardData:
	budget[0] -= 1
	if depth > MAX_DEPTH or budget[0] < 0:
		return null
	if typeof(raw) == TYPE_STRING:
		var path: String = plain_if_gone(raw)
		if not path.begins_with("res://") or not ResourceLoader.exists(path):
			return null
		return load(path) as CardData
	if typeof(raw) != TYPE_DICTIONARY or raw.size() != 2:
		return null
	var recipe: Dictionary = raw
	if not recipe.has("first") or not recipe.has("second"):
		return null
	var first_card: CardData = _decode(recipe["first"], depth + 1, budget)
	if first_card == null:
		return null
	var second_card: CardData = _decode(recipe["second"], depth + 1, budget)
	if second_card == null:
		return null
	return CardMerger.merge(first_card, second_card)


## [param path], or the path of its plain card when it names a hexed card that no longer exists.
static func plain_if_gone(path: String) -> String:
	if not path.begins_with(CardHexes.HEXED_DIR + "/") or not path.ends_with(HEXED_SUFFIX) or ResourceLoader.exists(path):
		return path
	return CARDS_DIR.path_join(path.get_file().trim_suffix(HEXED_SUFFIX) + ".tres")
