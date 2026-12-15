class_name CardMerger
extends RefCounted
## Cauldron merge rule (SDD 8.4): the new card takes its EFFECTS (and name, art,
## target rule and rules text) from one card and its MANA COST
## from the other. Always returns a brand new [CardData]; the sources are never
## mutated because they are shared resources.

const NAME_SUFFIX := " Bake"


static func merge(effect_card: CardData, cost_card: CardData) -> CardData:
	if effect_card == null or cost_card == null:
		return null
	var merged: CardData = effect_card.duplicate(true) as CardData
	# Deep copy the effects too, so no effect resource is shared with the sources.
	var copied: Array[CardEffect] = []
	for effect: CardEffect in effect_card.effects:
		copied.append(effect.duplicate(true) as CardEffect if effect != null else null)
	merged.effects = copied
	merged.resource_path = ""
	merged.display_name = make_name(effect_card.display_name, cost_card.display_name)
	merged.cost = cost_card.cost
	merged.dynamic_cost = cost_card.dynamic_cost
	merged.rarity = maxi(effect_card.rarity, cost_card.rarity) as CardData.Rarity
	# The recipe a save stores (see CardRefs); set after the duplicate, which does not carry it.
	merged.merged_from = [effect_card, cost_card] as Array[CardData]
	return merged


## "Sticky Sweep" + "Iced Bulwark" -> "Sticky-Iced Bake". Merged names stay short:
## only the first word of each name is used.
static func make_name(effect_name: String, cost_name: String) -> String:
	return "%s-%s%s" % [_first_word(effect_name), _first_word(cost_name), NAME_SUFFIX]


static func _first_word(card_name: String) -> String:
	var clean: String = card_name.trim_suffix(NAME_SUFFIX).strip_edges()
	var space: int = clean.find(" ")
	if space > 0:
		clean = clean.substr(0, space)
	return clean if not clean.is_empty() else "Mystery"
