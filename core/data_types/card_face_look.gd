@tool
class_name CardFaceLook
extends Resource
## How a card's face is drawn by [CardView] through [code]core/ui/card_face.gdshader[/code]: the metal frame of each
## rarity, the panels, the procedural art and the foil that plays over the card as the pointer moves (after the
## holographic trading cards of pokemon-cards-css: rainbow bands, glitter, a glare under the pointer). The text is drawn
## on top of the face, so the foil never washes it out. Edit [code]data/ui/card_face_look.tres[/code].
## The body colours come from [CardKindPalette]; a hexed card's frame from [HexedLook].
## A school in [member pages] is drawn as a spell page instead ([CardPageLook]) and uses nothing else from here but
## [member selected_color].

const DEFAULT_PATH := "res://data/ui/card_face_look.tres"

## The spell page look of a school ([enum CardData.School] -> look). A school without one keeps the face below.
@export var pages: Dictionary[CardData.School, CardPageLook] = {}

@export_group("Frame")
## Width of the metal frame round the card, in pixels.
@export_range(2.0, 16.0, 0.5) var frame_width: float = 7.0
## Corner radius of the card, in pixels.
@export_range(0.0, 30.0, 0.5) var corner_radius: float = 12.0
## Frame metal of each rarity: Common, Uncommon, Rare, Legendary.
@export var frame_common: Color = Color(0.56, 0.47, 0.38)
@export var frame_uncommon: Color = Color(0.68, 0.76, 0.88)
@export var frame_rare: Color = Color(0.95, 0.74, 0.3)
@export var frame_legendary: Color = Color(0.7, 0.4, 1.0)
## Frame of a card picked in a picker (and its glow inwards).
@export var selected_color: Color = Color(0.3, 1.0, 0.5)

@export_group("Panels")
## The cost gem's stone (a deep night blue); its rim takes the frame's metal.
@export var gem_color: Color = Color(0.1, 0.12, 0.3)
## Darkness of the name banner and the text panel laid over the body (0 = invisible, 1 = black).
@export_range(0.0, 1.0, 0.01) var banner_darkness: float = 0.4
@export_range(0.0, 1.0, 0.01) var text_panel_darkness: float = 0.45
## Faint stars printed on the body, like a dream pattern (0 = none).
@export_range(0.0, 1.0, 0.01) var body_stars: float = 0.35

@export_group("Art")
## The night sky at the top of the art window; the horizon takes the card's own colour.
@export var sky_color: Color = Color(0.04, 0.05, 0.16)
## The glowing emblem in the middle of the art (sword burst, shield, moon, rings, sparkle by what the card does).
@export var emblem_color: Color = Color(1.0, 0.96, 0.86)
@export var moon_color: Color = Color(1.0, 0.95, 0.78)

@export_group("Foil")
## Foil strength of each rarity (0 = none): Uncommon (rainbow over the art), Rare (rainbow on the frame and body),
## Legendary (cosmos over the whole card).
@export_range(0.0, 1.5, 0.01) var foil_uncommon: float = 0.8
@export_range(0.0, 1.5, 0.01) var foil_rare: float = 0.85
@export_range(0.0, 1.5, 0.01) var foil_legendary: float = 1.0
## Glitter flakes over the foil (0 = none).
@export_range(0.0, 2.0, 0.01) var glitter: float = 1.0
## The soft light under the pointer while the card is hovered (0 = none).
@export_range(0.0, 1.0, 0.01) var glare: float = 0.5
## How far the foil drifts by itself while the card rests (0 = still until hovered), and how fast.
@export_range(0.0, 1.0, 0.01) var idle_drift: float = 0.18
@export_range(0.0, 3.0, 0.01) var idle_speed: float = 0.35
## Seconds the foil takes to follow the pointer in and out of a hover.
@export_range(0.01, 1.0, 0.01) var hover_ease: float = 0.15

static var _default: CardFaceLook


## The project look (cached), or built-in defaults when the file is missing.
static func get_default() -> CardFaceLook:
	if _default == null:
		_default = load(DEFAULT_PATH) as CardFaceLook if ResourceLoader.exists(DEFAULT_PATH) else CardFaceLook.new()
	return _default


## The spell page look of [param card], or null when its school has none.
func page_of(card: CardData) -> CardPageLook:
	return pages.get(card.school) if card != null else null


## The frame metal of [param rarity] ([enum CardData.Rarity]).
func frame_color_of(rarity: int) -> Color:
	return [frame_common, frame_uncommon, frame_rare, frame_legendary][clampi(rarity, 0, 3)]


## The foil strength of [param rarity]: none on a Common.
func foil_of(rarity: int) -> float:
	return [0.0, foil_uncommon, foil_rare, foil_legendary][clampi(rarity, 0, 3)]
