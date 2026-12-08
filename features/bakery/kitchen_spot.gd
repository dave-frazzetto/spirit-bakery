class_name KitchenSpot
extends Button
## A clickable spot in the kitchen (working table, pantry, door, orders board, shop). Draws a labelled
## placeholder block through ArtView and highlights on hover. Emits the normal
## Button signal [signal BaseButton.pressed] when clicked. A spot can carry a small note
## ([method set_note], e.g. "Today's baking is done") and be locked ([method set_locked]: disabled and dimmed,
## its tooltip saying why; in touch mode a long press shows it).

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
## Scene drawn as this spot's art (e.g. the cauldron), instantiated inside the art block at runtime so the spot's
## hover and lock tints apply to it. Instancing it from code (not as a child added under the instanced spot in the
## kitchen scene) keeps it in exported builds: a node added below an instanced scene's inner node was dropped by the
## web export.
@export var art_scene: PackedScene
## Brightness multiplier applied to the art while the mouse is over the spot.
@export_range(1.0, 2.0, 0.05) var hover_brightness: float = 1.25
## Brightness of the art while the spot is locked.
@export_range(0.1, 1.0, 0.05) var locked_brightness: float = 0.5

var _locked: bool = false
var _art_node: Node = null

@onready var _art: ArtView = %Art
@onready var _note: Label = %Note


func _ready() -> void:
	_art.label_text = spot_label
	_art.color = art_color
	_art.texture = art_texture
	if art_scene != null:
		_art_node = art_scene.instantiate()
		if _art_node is Control:
			(_art_node as Control).set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			(_art_node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		_art.add_child(_art_node)
	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))


## The instance of [member art_scene] (null when the spot has none).
func art_node() -> Node:
	return _art_node


## Shows [param text] as a small note on the spot; "" hides it.
func set_note(text: String) -> void:
	_note.text = text
	_note.visible = not text.is_empty()


func note_text() -> String:
	return _note.text if _note.visible else ""


## Locks the spot (disabled, dimmed, [param reason] as tooltip and note) or unlocks it ("" tooltip).
func set_locked(locked: bool, reason: String = "") -> void:
	_locked = locked
	disabled = locked
	tooltip_text = reason if locked else ""
	set_note(reason if locked else "")
	mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN if locked else Control.CURSOR_POINTING_HAND
	_on_hover(false)


func is_locked() -> bool:
	return _locked


func _on_hover(hovered: bool) -> void:
	var tone: float = locked_brightness if _locked else (hover_brightness if hovered else 1.0)
	_art.modulate = Color(tone, tone, tone, 1.0)
