class_name CardMerger
extends RefCounted
## Cauldron merge rule (SDD 8.4): the new card does BOTH cards' effects (the first card's, then the second's) for the
## SUM of their mana costs. The two sources stay in the deck; the cauldron only adds the new card. Always returns a
## brand new [CardData]; the sources are never mutated because they are shared resources.
##
## Choices where the design was silent:
## - Kind, school, art and flavour come from the first card; rarity is always Legendary; the name is both full names.
## - Each effect keeps the target of its own card: an effect that inherits its card's rule gets that rule written in
##   (every enemy for a Sweep source, the witch for a self card), so Sweep only widens the sweep card's effects. A plain
##   front-enemy effect stays inherited, so the merged card aims like any attack.
## - Ethereal and Moon-phase are the union (Moon-phase asks the larger Moonlight cost). The merged card itself has no
##   Sweep, Wildcard, Fits anywhere or dynamic cost.
## - Cards that make no sense in a sum are not structural sources ([method is_valid_source]): tokens, Wildcard,
##   Fits anywhere and R.E.M.-style dynamic cost cards.
## - The cauldron takes only SINGLE-colour cards ([method can_merge_card], ADR
##   card-colours-show-utility-halves-and-linkers-are-their-own-pink-kind): never a two-colour card (Attack + Defense,
##   Attack + Utility, Defense + Utility: already doubles), never a Linker (always pink), never a Legendary (a merged card
##   is never merged again), never a curse.
## - The two cards must be of different types ([method can_pair], ADR the-cauldron-merges-only-two-cards-of-different-types):
##   a type is the colour role [method CardKindPalette.role_of] gives, so the two must be of different colours.
## - [method merge] itself only refuses the structural misfits ([method is_valid_source]), so a saved recipe made under
##   older rules (two same-type cards, a merged card merged again) still rebuilds on load.
## - The rules text is always generated from both cards' effects (an explicit rules text of a source is not copied).
## - Spend gates (PRD new-moonlight-meter FR-10): the merged card has ONE gate, first in its effects, asking the sum of the
##   sources' costs, at most the Moonlight cap ([method gate_cap]). Lit, the paid effects of both halves fire; unlit,
##   neither does.

const MAX_COST := 9
## The Moonlight cap when the combat settings cannot be read.
const DEFAULT_GATE_CAP := 15
const COMBAT_SETTINGS_PATH := "res://data/combat/combat_settings.tres"


## Whether [param card] may go into the cauldron at all: a valid source ([method is_valid_source]), not Legendary, not
## a Linker, and drawn in one colour (attack, defense, spender or utility; [method CardKindPalette.is_single_colour]).
static func can_merge_card(card: CardData) -> bool:
	if not is_valid_source(card) or card.rarity == CardData.Rarity.LEGENDARY or card.kind == CardData.Kind.LINKER:
		return false
	var role: CardKindPalette.Role = CardKindPalette.role_of(card)
	return CardKindPalette.is_single_colour(role) and role != CardKindPalette.Role.LINK \
			and role != CardKindPalette.Role.CURSE


## Whether the cauldron may put the two cards together: both accepted ([method can_merge_card]) and of different types
## ([method types_differ]).
static func can_pair(first: CardData, second: CardData) -> bool:
	return can_merge_card(first) and can_merge_card(second) and types_differ(first, second)


## Whether [param first] and [param second] share no colour ([method colors_of_role] of
## [method CardKindPalette.role_of]).
static func types_differ(first: CardData, second: CardData) -> bool:
	var a: Array[StringName] = colors_of_role(CardKindPalette.role_of(first))
	for color: StringName in colors_of_role(CardKindPalette.role_of(second)):
		if a.has(color):
			return false
	return true


## The colours a role is drawn with, as names: the type of a card for the cauldron. A two-colour role names both.
static func colors_of_role(role: CardKindPalette.Role) -> Array[StringName]:
	match role:
		CardKindPalette.Role.ATTACK:
			return [&"red"]
		CardKindPalette.Role.DEFENSE:
			return [&"blue"]
		CardKindPalette.Role.ATTACK_DEFENSE:
			return [&"red", &"blue"]
		CardKindPalette.Role.ATTACK_UTILITY:
			return [&"red", &"purple"]
		CardKindPalette.Role.DEFENSE_UTILITY:
			return [&"blue", &"purple"]
		CardKindPalette.Role.SPENDER:
			return [&"yellow"]
		CardKindPalette.Role.LINK:
			return [&"pink"]
		CardKindPalette.Role.CURSE:
			return [&"curse"]
	return [&"purple"]


## Whether some two cards of [param cards] may be paired ([method can_pair]).
static func has_valid_pair(cards: Array[CardData]) -> bool:
	for i: int in cards.size():
		if not can_merge_card(cards[i]):
			continue
		for j: int in range(i + 1, cards.size()):
			if can_pair(cards[i], cards[j]):
				return true
	return false


## The structural rule of [method merge]: cards that make no sense in a sum (tokens, Wildcard, Fits anywhere, dynamic
## cost) are never sources. Looser than [method can_merge_card] so saved recipes keep rebuilding.
static func is_valid_source(card: CardData) -> bool:
	return card != null and not card.token and not card.wildcard and not card.fits_anywhere and not card.dynamic_cost


## Builds the merged card of [param first] and [param second] (null when either is not [method is_valid_source]). The
## cauldron checks [method can_pair] before; a save rebuilding a recipe does not.
static func merge(first: CardData, second: CardData) -> CardData:
	if not is_valid_source(first) or not is_valid_source(second):
		return null
	var merged := CardData.new()
	merged.display_name = make_name(first.display_name, second.display_name)
	merged.description = first.description
	merged.art = first.art
	merged.placeholder_color = first.placeholder_color
	merged.kind = first.kind
	merged.school = first.school
	merged.rarity = CardData.Rarity.LEGENDARY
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
	var gate: SpendMoonlightEffect = merged_gate(first, second)
	if gate != null:
		effects.append(gate)
	_append_effects(effects, first)
	_append_effects(effects, second)
	merged.effects = effects
	# A card is a Linker exactly when it links: an old save's recipe may carry a Moon-phase second source.
	if merged.is_link_card():
		merged.kind = CardData.Kind.LINKER
	# The recipe a save stores (see CardRefs); a plain var, not copied by duplicate().
	merged.merged_from = [first, second] as Array[CardData]
	return merged


## The one spend gate of a merge of [param first] and [param second]: a fresh gate asking the sum of their gates' costs
## (at most [method gate_cap]). Null when neither card has a gate.
static func merged_gate(first: CardData, second: CardData) -> SpendMoonlightEffect:
	var gates: Array[SpendMoonlightEffect] = []
	for card: CardData in [first, second]:
		for effect: CardEffect in card.effects:
			if effect is SpendMoonlightEffect:
				gates.append(effect as SpendMoonlightEffect)
	if gates.is_empty():
		return null
	var gate := SpendMoonlightEffect.new()
	var total: int = 0
	for g: SpendMoonlightEffect in gates:
		total += g.cost
	gate.cost = mini(total, gate_cap())
	return gate


## The Moonlight cap of the combat settings ([member CombatSettings.moonlight_cap]): a merged gate never asks more.
static func gate_cap() -> int:
	if ResourceLoader.exists(COMBAT_SETTINGS_PATH):
		var settings: Resource = load(COMBAT_SETTINGS_PATH)
		var cap: Variant = settings.get("moonlight_cap") if settings != null else null
		if cap is int and int(cap) > 0:
			return int(cap)
	return DEFAULT_GATE_CAP


## Deep copies of [param source]'s effects but its spend gate (the merge has one of its own, [method merged_gate]), each
## pinned to the source's own target rule.
static func _append_effects(into: Array[CardEffect], source: CardData) -> void:
	var rule: Targeting.Rule = source.effective_target_rule()
	var plain_front: bool = rule == Targeting.Rule.OPPONENT_FRONT or rule == Targeting.Rule.INHERIT
	for effect: CardEffect in source.effects:
		if effect == null or effect is SpendMoonlightEffect:
			continue
		var copy: CardEffect = effect.duplicate(true) as CardEffect
		if copy.target == Targeting.Rule.INHERIT and copy.uses_target() and not plain_front:
			copy.target = rule
		into.append(copy)


## "Pillow Punch" + "Dreamcatcher" -> "Pillow Punch Dreamcatcher": the two full names, first card first. A merged
## card's name is used as is when it is merged again.
static func make_name(first_name: String, second_name: String) -> String:
	var parts: PackedStringArray = []
	for part: String in [first_name, second_name]:
		var clean: String = part.strip_edges()
		if not clean.is_empty():
			parts.append(clean)
	return " ".join(parts) if not parts.is_empty() else "Mystery"
