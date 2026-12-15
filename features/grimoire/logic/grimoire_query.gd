class_name GrimoireQuery
extends RefCounted
## What the Grimoire shows: a search text, optional school / kind / rarity filters and a sort order, applied to a
## list of cards. Node-free, so it is unit-tested headless; the Grimoire scene only edits a query and shows
## [method apply]'s result.

enum Sort { COST, NAME, SCHOOL, RARITY }

## -1 in a filter means "any".
const ANY := -1

## Case-insensitive text looked for in the card's name, rules text and flavour text. Empty matches every card.
var text: String = ""
## A [enum CardData.School] value, or [constant ANY].
var school: int = ANY
## A [enum CardData.Kind] value, or [constant ANY].
var kind: int = ANY
## A [enum CardData.Rarity] value, or [constant ANY].
var rarity: int = ANY
var sort: Sort = Sort.COST


## Whether [param card] passes every filter.
func matches(card: CardData) -> bool:
	if card == null:
		return false
	if school != ANY and card.school != school:
		return false
	if kind != ANY and card.kind != kind:
		return false
	if rarity != ANY and card.rarity != rarity:
		return false
	var needle: String = text.strip_edges().to_lower()
	if needle.is_empty():
		return true
	for haystack: String in [card.display_name, card.get_rules_text(), card.description]:
		if haystack.to_lower().contains(needle):
			return true
	return false


## The cards of [param cards] that pass the filters, in [member sort] order (ties by cost, then name). [param cards] is not changed.
func apply(cards: Array[CardData]) -> Array[CardData]:
	var out: Array[CardData] = cards.filter(matches)
	out.sort_custom(_before)
	return out


func _before(a: CardData, b: CardData) -> bool:
	var ka: int = _key(a)
	var kb: int = _key(b)
	if ka != kb:
		return ka < kb
	if sort != Sort.COST and sort != Sort.NAME and a.cost != b.cost:
		return a.cost < b.cost
	return a.display_name.naturalnocasecmp_to(b.display_name) < 0


func _key(card: CardData) -> int:
	match sort:
		Sort.COST:
			return card.cost
		Sort.SCHOOL:
			return card.school
		Sort.RARITY:
			return card.rarity
	return 0


## Every non-token, non-hexed [CardData] saved in [param dir] (a res:// folder, not recursive: tokens and hexed cards
## live in its tokens/ and hexed/ folders), in file order. Other files (the cards CSV) are skipped. Uses
## [method ResourceLoader.list_directory], so it also works in exported builds (remapped .tres files).
static func load_cards(dir: String) -> Array[CardData]:
	var out: Array[CardData] = []
	for file: String in ResourceLoader.list_directory(dir):
		if not file.ends_with(".tres"):
			continue
		var res: Resource = load(dir.path_join(file))
		if res is CardData and not (res as CardData).token and not (res as CardData).hexed:
			out.append(res as CardData)
	return out
