class_name CardKindPalette
extends Resource
## Colour and display name of each [enum CardData.Kind]. Edit `data/card_kind_palette.tres`.

const DEFAULT_PATH := "res://data/card_kind_palette.tres"

@export var attack_color: Color = Color(0.95, 0.55, 0.2)
@export var defense_color: Color = Color(0.3, 0.55, 0.95)
@export var utility_color: Color = Color(0.65, 0.4, 0.9)
## Card border of Legendary (cauldron-made) cards.
@export var legendary_border_color: Color = Color(0.7, 0.3, 1.0)
@export var attack_name: String = "Attack"
@export var defense_name: String = "Defense"
@export var utility_name: String = "Utility"

static var _default: CardKindPalette


## The project palette (cached), or built-in defaults when the file is missing.
static func get_default() -> CardKindPalette:
	if _default == null:
		_default = load(DEFAULT_PATH) as CardKindPalette if ResourceLoader.exists(DEFAULT_PATH) else CardKindPalette.new()
	return _default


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
