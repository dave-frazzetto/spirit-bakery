class_name CardData
extends Resource
## A player card (SDD 7.7). Pure data, edited in the inspector as a .tres file.

enum Rarity { COMMON, UNCOMMON, RARE }
## The card's colour family, used by the "same colour" sequence combination. Colours and names are in
## [CardKindPalette] (data/card_kind_palette.tres).
enum Kind { ATTACK, DEFENSE, UTILITY }

## Card name shown on the card.
@export var display_name: String = "New Card"
## Flavor text. If [member rules_text] is empty the card view builds rules text
## from the effects' descriptions.
@export_multiline var description: String = ""
## Optional explicit rules text shown on the card (overrides generated text).
@export_multiline var rules_text: String = ""
## Card art. Empty for now: the card view draws a placeholder.
@export var art: Texture2D
## Placeholder colour used while there is no art.
@export var placeholder_color: Color = Color(0.85, 0.75, 0.6)
## Colour family: Attack (orange), Defense (blue) or Utility (purple). Cards of one kind can chain as a
## "same colour" sequence.
@export var kind: Kind = Kind.ATTACK
## Used by the reward generator.
@export var rarity: Rarity = Rarity.COMMON
## Mana needed to play the card. Every card sacrificed gives the same flat mana
## ([member CombatSettings.sacrifice_mana]), so cards have no sacrifice value of their own.
@export_range(0, 9) var cost: int = 0
## Default target for effects whose own target is INHERIT.
@export var target_rule: Targeting.Rule = Targeting.Rule.OPPONENT_FRONT
## Effects applied in order every time the card resolves (play and every replay).
@export var effects: Array[CardEffect] = []


## Rules text shown on the card: explicit text, otherwise the effects' descriptions.
func get_rules_text() -> String:
	if not rules_text.is_empty():
		return rules_text
	var parts: PackedStringArray = []
	for effect: CardEffect in effects:
		if effect == null:
			continue
		var text: String = effect.describe()
		if not text.is_empty():
			parts.append(text)
	return ". ".join(parts)
