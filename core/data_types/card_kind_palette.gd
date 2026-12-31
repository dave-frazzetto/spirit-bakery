class_name CardKindPalette
extends Resource
## Card colours and kind names. Edit `data/card_kind_palette.tres`.
##
## A card's colour comes from what it does, never set by hand (PRD new-moonlight-meter FR-18, FR-19; [method colors_of];
## ADR card-colours-show-utility-halves-and-linkers-are-their-own-pink-kind): link cards pink, spender yellow, attack red,
## defense blue, utility purple. A plain card that does two of attack / defense / utility has two solid halves side by
## side (red + blue wins when it does all three). The kind NAME ([method name_of]) follows [member CardData.kind]; it is
## no longer printed on the card face.

const DEFAULT_PATH := "res://data/card_kind_palette.tres"

@export_group("Card colours")
## Cards that hurt enemies (damage, halving).
@export var attack_color: Color = Color(0.9, 0.25, 0.25)
## Cards that protect the witch (block, Shield).
@export var defense_color: Color = Color(0.3, 0.55, 0.95)
## Spenders: cards with a "Spend N:" gate on the Moonlight meter.
@export var spender_color: Color = Color(1.0, 0.8, 0.15)
## Link cards: Moon-phase, Wildcard, dynamic cost (X+1), Fits anywhere.
@export var link_color: Color = Color(1.0, 0.35, 0.65)
## Utility: everything that neither hurts enemies nor protects (draw, mana, statuses, Echo...).
@export var utility_color: Color = Color(0.58, 0.4, 0.95)
## Enemy-only cards that hurt the witch herself (Spore): Parasite red shadow, darker than an attack card.
@export var curse_color: Color = Color(0.639, 0.122, 0.2)
## How much a colour is darkened for a card's body, so the light text stays readable on it (0 = the colour itself).
@export_range(0.0, 1.0) var body_darken: float = 0.6
@export_group("Kind names")
@export var attack_name: String = "Attack"
@export var defense_name: String = "Defense"
@export var utility_name: String = "Utility"
@export var linker_name: String = "Linker"
@export var spender_name: String = "Spender"
@export var curse_name: String = "Curse"
## Between the two names of a double kind.
@export var double_joint: String = " + "
## What the tooltip adds after a spender's kind.
@export var spender_note: String = ": uses Moonlight"

static var _default: CardKindPalette


## The project palette (cached), or built-in defaults when the file is missing.
static func get_default() -> CardKindPalette:
	if _default == null:
		_default = load(DEFAULT_PATH) as CardKindPalette if ResourceLoader.exists(DEFAULT_PATH) else CardKindPalette.new()
	return _default


## What a card does, as its colours tell it (and the face's art emblem, [CardView]). The numbers are fixed: the card face
## shader reads them (card_face.gdshader).
enum Role { ATTACK, DEFENSE, ATTACK_DEFENSE, SPENDER, LINK, UTILITY, CURSE, ATTACK_UTILITY, DEFENSE_UTILITY }


## The role of [param card], from what it does (ADR card-colours-show-utility-halves-and-linkers-are-their-own-pink-kind):
## - a link card ([constant CardData.Kind.LINKER] or [method CardData.is_link_card]), whatever else it does, even a
##   spender (R.E.M.): Linkers are always plain pink;
## - a spender (it spends Moonlight), whatever else it does;
## - otherwise by its effects: attack ([method CardEffect.hurts_opponents]), defense ([method CardEffect.protects]) and
##   utility ([method CardEffect.is_utility]: draw, mana, statuses, Echo...). At most two halves: attack and defense
##   together win over utility; attack or defense with utility is half purple; utility alone is purple;
## - an enemy card that only hurts the witch (Spore) is a curse.
static func role_of(card: CardData) -> Role:
	if card == null:
		return Role.UTILITY
	if card.kind == CardData.Kind.LINKER or card.is_link_card():
		return Role.LINK
	if card.has_spend_gate():
		return Role.SPENDER
	var attack: bool = false
	var defense: bool = false
	var utility: bool = false
	var self_harm: bool = false
	for effect: CardEffect in card.effects:
		if effect == null:
			continue
		if effect.hurts_opponents(card.target_rule):
			attack = true
		elif effect.deals_damage():
			self_harm = true
		if effect.protects(card.target_rule):
			defense = true
		if effect.is_utility(card.target_rule):
			utility = true
	if attack and defense:
		return Role.ATTACK_DEFENSE
	if attack:
		return Role.ATTACK_UTILITY if utility else Role.ATTACK
	if defense:
		return Role.DEFENSE_UTILITY if utility else Role.DEFENSE
	if self_harm and not utility:
		return Role.CURSE
	return Role.UTILITY


## Whether [param role] is drawn in one colour (the cauldron takes only those, [method CardMerger.can_merge_card]).
static func is_single_colour(role: Role) -> bool:
	return role != Role.ATTACK_DEFENSE and role != Role.ATTACK_UTILITY and role != Role.DEFENSE_UTILITY


## The one or two colours of [param card], left to right, from its [method role_of]: a link card is pink, a spender
## yellow, a plain card red when it attacks, blue when it defends, red and blue when it does both, red and purple or blue
## and purple with a utility effect beside; a curse (Spore) is the curse colour; anything else (draw, utility) purple.
func colors_of(card: CardData) -> Array[Color]:
	return colors_of_role(role_of(card))


## The colours of [param role], left to right.
func colors_of_role(role: Role) -> Array[Color]:
	match role:
		Role.SPENDER:
			return [spender_color]
		Role.LINK:
			return [link_color]
		Role.ATTACK_DEFENSE:
			return [attack_color, defense_color]
		Role.ATTACK_UTILITY:
			return [attack_color, utility_color]
		Role.DEFENSE_UTILITY:
			return [defense_color, utility_color]
		Role.ATTACK:
			return [attack_color]
		Role.DEFENSE:
			return [defense_color]
		Role.CURSE:
			return [curse_color]
	return [utility_color]


## [method colors_of] darkened for a card body ([member body_darken]), so text stays readable on it.
func body_colors_of(card: CardData) -> Array[Color]:
	var out: Array[Color] = []
	for color: Color in colors_of(card):
		out.append(color.darkened(body_darken))
	return out


## Colour of a [enum CardData.Kind] (a Linker is the link pink).
func color_of(kind: CardData.Kind) -> Color:
	match kind:
		CardData.Kind.DEFENSE:
			return defense_color
		CardData.Kind.UTILITY:
			return utility_color
		CardData.Kind.LINKER:
			return link_color
	return attack_color


## The name of a [enum CardData.Kind] (the combat's link hints); [method name_of_role] names what the symbol shows.
func name_of(kind: CardData.Kind) -> String:
	match kind:
		CardData.Kind.DEFENSE:
			return defense_name
		CardData.Kind.UTILITY:
			return utility_name
		CardData.Kind.LINKER:
			return linker_name
	return attack_name


## The kind of a card in words, as its symbol tells it: "Attack + Utility", "Spender".
func name_of_role(role: Role) -> String:
	match role:
		Role.ATTACK:
			return attack_name
		Role.DEFENSE:
			return defense_name
		Role.UTILITY:
			return utility_name
		Role.SPENDER:
			return spender_name
		Role.LINK:
			return linker_name
		Role.ATTACK_DEFENSE:
			return attack_name + double_joint + defense_name
		Role.ATTACK_UTILITY:
			return attack_name + double_joint + utility_name
		Role.DEFENSE_UTILITY:
			return defense_name + double_joint + utility_name
	return curse_name
