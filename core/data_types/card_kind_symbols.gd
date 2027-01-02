@tool
class_name CardKindSymbols
extends Resource
## The symbol of each kind of card, told apart by shape alone (ADR dreams-cards-are-white-spell-pages-and-a-symbol-names-the-kind):
## white pixel art, 19x19, see-through where a double kind is cut out, drawn on a ribbon in the kind's colour
## ([method CardPageLook.ribbon_colors_of]). The kind is [method CardKindPalette.role_of]. Edit
## [code]data/ui/card_kind_symbols.tres[/code]. A second file of this class holds the placeholder art of each kind
## ([member CardPageLook.placeholders]).

const DEFAULT_PATH := "res://data/ui/card_kind_symbols.tres"

@export var attack: Texture2D
@export var defense: Texture2D
@export var utility: Texture2D
@export var spender: Texture2D
@export var linker: Texture2D
## A spender whose clause was not paid (sequence column): the crescent as an outline.
@export var spender_unpaid: Texture2D
@export_group("Double kinds")
@export var attack_defense: Texture2D
@export var attack_utility: Texture2D
@export var defense_utility: Texture2D

static var _default: CardKindSymbols


## The project's symbols (cached), or none when the file is missing.
static func get_default() -> CardKindSymbols:
	if _default == null:
		_default = load(DEFAULT_PATH) as CardKindSymbols if ResourceLoader.exists(DEFAULT_PATH) else CardKindSymbols.new()
	return _default


## The symbol of [param role]; null for a curse (the Spore has none).
func symbol_of(role: CardKindPalette.Role) -> Texture2D:
	match role:
		CardKindPalette.Role.ATTACK:
			return attack
		CardKindPalette.Role.DEFENSE:
			return defense
		CardKindPalette.Role.UTILITY:
			return utility
		CardKindPalette.Role.SPENDER:
			return spender
		CardKindPalette.Role.LINK:
			return linker
		CardKindPalette.Role.ATTACK_DEFENSE:
			return attack_defense
		CardKindPalette.Role.ATTACK_UTILITY:
			return attack_utility
		CardKindPalette.Role.DEFENSE_UTILITY:
			return defense_utility
	return null
