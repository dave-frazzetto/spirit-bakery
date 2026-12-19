class_name HexedLook
extends Resource
## How a hexed card's border looks (PRD hexed-cards): an iridescent purple-to-gold ring that slowly flows around the
## card, with a light sweep every few seconds. Edit `data/ui/hexed_card_look.tres`; the shader is
## the face shader `core/ui/card_face.gdshader` (its frame).

const DEFAULT_PATH := "res://data/ui/hexed_card_look.tres"

@export var purple: Color = Color(0.55, 0.22, 0.95)
@export var gold: Color = Color(1.0, 0.8, 0.28)
## The light that sweeps across the border.
@export var highlight: Color = Color(1.0, 0.97, 0.85)
## Width of the border ring, in pixels of the unscaled card.
@export_range(1.0, 16.0, 0.5) var border_width: float = 5.0
## How fast the purple and gold flow around the ring (turns per second).
@export_range(0.0, 2.0, 0.01) var flow_speed: float = 0.12
## How many purple-gold cycles fit around the ring.
@export_range(1, 8) var flow_cycles: int = 2
## Seconds between two light sweeps.
@export_range(0.5, 20.0, 0.1) var sweep_period: float = 4.0
## Width of the sweeping light (fraction of the card's diagonal).
@export_range(0.02, 0.6, 0.01) var sweep_width: float = 0.14
@export_range(0.0, 1.0, 0.01) var sweep_strength: float = 0.9

static var _default: HexedLook


## The project look (cached), or the built-in defaults when the file is missing.
static func get_default() -> HexedLook:
	if _default == null:
		_default = load(DEFAULT_PATH) as HexedLook if ResourceLoader.exists(DEFAULT_PATH) else HexedLook.new()
	return _default
