class_name CardMerger
extends RefCounted
## Cauldron merge rule (SDD 8.4): the new card does BOTH cards' effects (the first card's, then the second's) for the
## SUM of their mana costs. The two sources stay in the deck; the cauldron only adds the new card. Always returns a
## brand new [CardData]; the sources are never mutated because they are shared resources.
##
## Choices where the design was silent:
## - Kind, school, art and flavour come from the first card; rarity is the higher of the two.
## - Each effect keeps the target of its own card: an effect that inherits its card's rule gets that rule written in
##   (every enemy for a Sweep source, the witch for a self card), so Sweep only widens the sweep card's effects. A plain
##   front-enemy effect stays inherited, so the merged card aims like any attack.
## - Ethereal and Moon-phase are the union (Moon-phase asks the larger Moonlight cost). The merged card itself has no
##   Sweep, Wildcard, Fits anywhere or dynamic cost.
## - Cards that make no sense in a sum are not accepted as inputs ([method can_merge_card]): tokens, Wildcard,
##   Fits anywhere and R.E.M.-style dynamic cost cards.
## - The rules text is always generated from both cards' effects (an explicit rules text of a source is not copied).

const NAME_SUFFIX := " Bake"
const MAX_COST := 9


## Whether [param card] may go into the cauldron at all.
static func can_merge_card(card: CardData) -> bool:
	return card != null and not card.token and not card.wildcard and not card.fits_anywhere and not card.dynamic_cost


## Whether the two cards can be merged together.
static func can_pair(first: CardData, second: CardData) -> bool:
	return can_merge_card(first) and can_merge_card(second)


static func merge(first: CardData, second: CardData) -> CardData:
	if not can_pair(first, second):
		return null
	var merged := CardData.new()
	merged.display_name = make_name(first.display_name, second.display_name)
	merged.description = first.description
	merged.art = first.art
	merged.placeholder_color = first.placeholder_color
	merged.kind = first.kind
	merged.school = first.school
	merged.rarity = maxi(first.rarity, second.rarity) as CardData.Rarity
	merged.cost = clampi(first.cost + second.cost, 0, MAX_COST)
	merged.ethereal = first.ethereal or second.ethereal
	merged.moon_phase = first.moon_phase or second.moon_phase
	if merged.moon_phase:
		var need: int = 0
		for card: CardData in [first, second]:
			if card.moon_phase:
				need = maxi(need, card.moon_phase_cost)
		merged.moon_phase_cost = need
	var effects: Array[CardEffect] = []
	_append_effects(effects, first)
	_append_effects(effects, second)
	merged.effects = effects
	# The recipe a save stores (see CardRefs); a plain var, not copied by duplicate().
	merged.merged_from = [first, second] as Array[CardData]
	return merged


## Deep copies of [param source]'s effects, each pinned to the source's own target rule.
static func _append_effects(into: Array[CardEffect], source: CardData) -> void:
	var rule: Targeting.Rule = source.effective_target_rule()
	var plain_front: bool = rule == Targeting.Rule.OPPONENT_FRONT or rule == Targeting.Rule.INHERIT
	for effect: CardEffect in source.effects:
		if effect == null:
			continue
		var copy: CardEffect = effect.duplicate(true) as CardEffect
		if copy.target == Targeting.Rule.INHERIT and copy.uses_target() and not plain_front:
			copy.target = rule
		into.append(copy)


## "Sticky Sweep" + "Iced Bulwark" -> "Sticky-Iced Bake". Merged names stay short:
## only the first word of each name is used.
static func make_name(first_name: String, second_name: String) -> String:
	return "%s-%s%s" % [_first_word(first_name), _first_word(second_name), NAME_SUFFIX]


static func _first_word(card_name: String) -> String:
	var clean: String = card_name.trim_suffix(NAME_SUFFIX).strip_edges()
	var space: int = clean.find(" ")
	if space > 0:
		clean = clean.substr(0, space)
	return clean if not clean.is_empty() else "Mystery"
