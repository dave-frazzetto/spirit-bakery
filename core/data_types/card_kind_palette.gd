class_name CardKindPalette
extends Resource
## Card colours and kind names. Edit `data/card_kind_palette.tres`.
##
## A card's colour comes from what it does, never set by hand (PRD new-moonlight-meter FR-18, FR-19; [method colors_of]):
## spender yellow, link cards pink, attack red, defense blue, everything else purple. A card has one colour; only a plain
## card that both attacks and defends has two solid halves side by side. The kind NAME ([method name_of]) still follows [member CardData.kind], as do Obi's casts.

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
## Everything else: draw, utility.
@export var utility_color: Color = Color(0.58, 0.4, 0.95)
## Enemy-only cards that hurt the witch herself (Spore).
@export var curse_color: Color = Color(0.3, 0.62, 0.5)
## How much a colour is darkened for a card's body, so the light text stays readable on it (0 = the colour itself).
@export_range(0.0, 1.0) var body_darken: float = 0.6
@export_group("Borders")
## Card border of Legendary (cauldron-made) cards.
@export var legendary_border_color: Color = Color(0.7, 0.3, 1.0)
@export_group("Kind names")
@export var attack_name: String = "Attack"
@export var defense_name: String = "Defense"
@export var utility_name: String = "Utility"

static var _default: CardKindPalette


## The project palette (cached), or built-in defaults when the file is missing.
static func get_default() -> CardKindPalette:
	if _default == null:
		_default = load(DEFAULT_PATH) as CardKindPalette if ResourceLoader.exists(DEFAULT_PATH) else CardKindPalette.new()
	return _default


## What a card does, as its colours tell it (and the face's art emblem, [CardView]).
enum Role { ATTACK, DEFENSE, ATTACK_DEFENSE, SPENDER, LINK, UTILITY, CURSE }


## The role of [param card], from what it does:
## - a spender (it spends Moonlight), whatever else it does;
## - a link card (Moon-phase, Wildcard, dynamic cost, Fits anywhere);
## - a plain card that attacks, defends, or does both;
## - an enemy card that only hurts the witch (Spore) is a curse; anything else (draw, utility) is utility.
static func role_of(card: CardData) -> Role:
	if card == null:
		return Role.UTILITY
	if card.has_spend_gate():
		return Role.SPENDER
	if card.moon_phase or card.wildcard or card.dynamic_cost or card.fits_anywhere:
		return Role.LINK
	var attack: bool = false
	var defense: bool = false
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
	if attack and defense:
		return Role.ATTACK_DEFENSE
	if attack:
		return Role.ATTACK
	if defense:
		return Role.DEFENSE
	if self_harm:
		return Role.CURSE
	return Role.UTILITY


## The one or two colours of [param card], left to right, from its [method role_of]: a spender is yellow, a link card
## pink, a plain card red when it attacks, blue when it defends, red and blue when it does both; a curse (Spore) is the
## curse colour; anything else (draw, utility) is purple.
func colors_of(card: CardData) -> Array[Color]:
	match role_of(card):
		Role.SPENDER:
			return [spender_color]
		Role.LINK:
			return [link_color]
		Role.ATTACK_DEFENSE:
			return [attack_color, defense_color]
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


## Colour of a [enum CardData.Kind] (the kind label's tint).
func color_of(kind: CardData.Kind) -> Color:
	match kind:
		CardData.Kind.DEFENSE:
			return defense_color
		CardData.Kind.UTILITY:
			return utility_color
	return attack_color


func name_of(kind: CardData.Kind) -> String:
	match kind:
		CardData.Kind.DEFENSE:
			return defense_name
		CardData.Kind.UTILITY:
			return utility_name
	return attack_name
