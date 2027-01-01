class_name CardKindLine
extends HBoxContainer
## One line that names a card's kind: its symbol ([CardKindSymbols]) on the kind's ribbon colour, then the words ("Attack + Utility").
## Used by the card tooltip, the touch inspector and the Grimoire (ADR
## dreams-cards-are-white-spell-pages-and-a-symbol-names-the-kind).

const SCENE_PATH := "res://core/ui/card_kind_line.tscn"
## A symbol is drawn at two screen pixels per pixel.
const SYMBOL_SCALE := 2.0
const PLATE_EDGE := 2.0

var _role: CardKindPalette.Role = CardKindPalette.Role.UTILITY
## The page look the plate takes its colours from; without one the plate stays dark blue.
var _look: CardPageLook

@onready var _plate: PanelContainer = %Plate
@onready var _symbol: TextureRect = %Symbol
@onready var _label: Label = %KindLabel


static func create() -> CardKindLine:
	return (load(SCENE_PATH) as PackedScene).instantiate() as CardKindLine


func _ready() -> void:
	_plate.draw.connect(_draw_plate)


## Shows the kind of [param card]; [param explain] adds what a spender is. [param text_scale] makes it bigger (touch).
func show_card(card: CardData, explain: bool = false, text_scale: float = 1.0) -> void:
	var role: CardKindPalette.Role = CardKindPalette.role_of(card)
	var palette: CardKindPalette = CardKindPalette.get_default()
	var symbol: Texture2D = CardKindSymbols.get_default().symbol_of(role)
	_role = role
	_look = CardFaceLook.get_default().page_of(card)
	_plate.queue_redraw()
	_plate.visible = symbol != null
	_symbol.texture = symbol
	if symbol != null:
		_symbol.custom_minimum_size = symbol.get_size() * SYMBOL_SCALE * text_scale
	_label.text = palette.name_of_role(role)
	if explain and role == CardKindPalette.Role.SPENDER and not card.spend_gate() is SpendFearEffect:
		_label.text += palette.spender_note
	_label.add_theme_font_size_override(&"font_size", roundi(TextStyle.px(TextStyle.Role.SMALL) * text_scale))


## The plate is a small ribbon: the kind's colours inside its edge.
func _draw_plate() -> void:
	if _look != null:
		_look.draw_ribbon(_plate, Rect2(Vector2.ZERO, _plate.size).grow(-PLATE_EDGE), _role)


func get_text() -> String:
	return _label.text
