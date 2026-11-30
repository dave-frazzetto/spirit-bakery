class_name KitchenSpot
extends Button
## A clickable spot in the kitchen (working table, pantry, door). Draws a labelled
## placeholder block through ArtView and highlights on hover. Emits the normal
## Button signal [signal BaseButton.pressed] when clicked.

## Name drawn on the placeholder block.
@export var spot_label: String = "Spot":
	set(value):
		spot_label = value
		if is_node_ready():
			_art.label_text = spot_label
## Placeholder block colour (replace by assigning [member art_texture]).
@export var art_color: Color = Color(0.6, 0.45, 0.3):
	set(value):
		art_color = value
		if is_node_ready():
			_art.color = art_color
## Real art for this spot; leave empty for the placeholder block.
@export var art_texture: Texture2D:
	set(value):
		art_texture = value
		if is_node_ready():
			_art.texture = art_texture
## Brightness multiplier applied to the art while the mouse is over the spot.
@export_range(1.0, 2.0, 0.05) var hover_brightness: float = 1.25

@onready var _art: ArtView = %Art


func _ready() -> void:
	_art.label_text = spot_label
	_art.color = art_color
	_art.texture = art_texture
	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))


func _on_hover(hovered: bool) -> void:
	var tone: float = hover_brightness if hovered else 1.0
	_art.modulate = Color(tone, tone, tone, 1.0)
