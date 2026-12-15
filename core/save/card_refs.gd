class_name CardRefs
extends RefCounted
## A card as saved data. A card with a resource path is saved as that path; a merged card (cauldron perk, no path) is
## a pure function of its two sources, so it is saved as the recipe `{"effect": ref, "cost": ref}` (refs nest: a merged
## card may be merged again). Node-free and static.
##
## Decoding is strict (null when anything is gone or malformed) and bounded, so a hand-edited file cannot make it loop
## or build an exponential card.

## Deepest merged-of-merged nesting accepted.
const MAX_DEPTH := 8
## Most refs (paths and recipes) one card may contain.
const MAX_REFS := 64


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
	var effect_ref: Variant = _encode(card.merged_from[0], depth + 1)
	var cost_ref: Variant = _encode(card.merged_from[1], depth + 1)
	if effect_ref == null or cost_ref == null:
		return null
	return {"effect": effect_ref, "cost": cost_ref}


## The card behind a saved ref, or null (path gone, not a CardData, malformed recipe, too deep or too big).
static func decode(raw: Variant) -> CardData:
	var budget: Array[int] = [MAX_REFS]
	return _decode(raw, 0, budget)


static func _decode(raw: Variant, depth: int, budget: Array[int]) -> CardData:
	budget[0] -= 1
	if depth > MAX_DEPTH or budget[0] < 0:
		return null
	if typeof(raw) == TYPE_STRING:
		var path: String = raw
		if not path.begins_with("res://") or not ResourceLoader.exists(path):
			return null
		return load(path) as CardData
	if typeof(raw) != TYPE_DICTIONARY or raw.size() != 2:
		return null
	var recipe: Dictionary = raw
	if not recipe.has("effect") or not recipe.has("cost"):
		return null
	var effect_card: CardData = _decode(recipe["effect"], depth + 1, budget)
	if effect_card == null:
		return null
	var cost_card: CardData = _decode(recipe["cost"], depth + 1, budget)
	if cost_card == null:
		return null
	return CardMerger.merge(effect_card, cost_card)
