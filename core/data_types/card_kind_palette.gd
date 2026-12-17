class_name CardKindPalette
extends Resource
## Card colours and kind names. Edit `data/card_kind_palette.tres`.
##
## A card's colour comes from what it does, never set by hand (PRD new-moonlight-meter FR-18, FR-19; [method colors_of]):
## attack red, defense blue, spender yellow, link cards pink, everything else purple. A card has one colour, or two solid
## halves side by side. The kind NAME ([method name_of]) still follows [member CardData.kind], as do Obi's casts.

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
## [member body_darken] for the spender yellow only: yellow is so bright that the light text (and the grey of an
## unpayable "Spend N:" clause) needs a darker body on it.
@export_range(0.0, 1.0) var spender_body_darken: float = 0.68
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


## The one or two colours of [param card], left to right, from what it does:
## - a link card (Moon-phase, Wildcard, dynamic cost, Fits anywhere) is pink, pink and yellow when it is a spender;
## - a spender is yellow, with red on its left when it attacks or blue when it defends;
## - a plain card is red when it attacks, blue when it defends, red and blue when it does both;
## - an enemy card that only hurts the witch (Spore) is the curse colour; anything else (draw, utility) is purple.
func colors_of(card: CardData) -> Array[Color]:
	if card == null:
		return [utility_color]
	var spender: bool = card.has_spend_gate()
	if card.moon_phase or card.wildcard or card.dynamic_cost or card.fits_anywhere:
		return [link_color, spender_color] if spender else [link_color]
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
	if spender:
		if attack:
			return [attack_color, spender_color]
		if defense:
			return [defense_color, spender_color]
		return [spender_color]
	if attack and defense:
		return [attack_color, defense_color]
	if attack:
		return [attack_color]
	if defense:
		return [defense_color]
	if self_harm:
		return [curse_color]
	return [utility_color]


## [method colors_of] darkened for a card body ([member body_darken], [member spender_body_darken] for the spender
## yellow), so text stays readable on it.
func body_colors_of(card: CardData) -> Array[Color]:
	var out: Array[Color] = []
	for color: Color in colors_of(card):
		out.append(color.darkened(spender_body_darken if color == spender_color else body_darken))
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
