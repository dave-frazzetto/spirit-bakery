class_name MapNodeView
extends Button
## One node icon on the dungeon map: a labelled ArtView block plus a state frame.
## Presents state only; the map decides what a click means and listens to
## [signal chosen].

signal chosen(node_id: StringName)

enum State { LOCKED, AVAILABLE, CURRENT, VISITED }

const KIND_COLORS: Array[Color] = [
	Color(0.75, 0.25, 0.25), # start
	Color(0.35, 0.55, 0.30), # cauldron
	Color(0.90, 0.55, 0.20), # campfire
	Color(0.45, 0.25, 0.50), # altar
	Color(0.72, 0.64, 0.48), # shop
	Color(0.62, 0.12, 0.18), # miniboss
]
const KIND_GLYPHS: Array[String] = ["><", "\\_/", "/\\", "_|_", "o=o", "X"]
const FRAME_COLORS: Dictionary[int, Color] = {
	State.LOCKED: Color(0.25, 0.22, 0.30),
	State.AVAILABLE: Color(1.0, 0.85, 0.25),
	State.CURRENT: Color(0.3, 1.0, 0.5),
	State.VISITED: Color(0.45, 0.45, 0.50),
}

var node_data: MapNodeData
var state: State = State.LOCKED

@onready var _art: ArtView = %Art
@onready var _frame: Panel = %Frame
@onready var _caption: Label = %Caption

var _frame_style: StyleBoxFlat


func _ready() -> void:
	_frame_style = StyleBoxFlat.new()
	_frame_style.bg_color = Color(0, 0, 0, 0)
	_frame_style.set_corner_radius_all(14)
	_frame.add_theme_stylebox_override(&"panel", _frame_style)
	pressed.connect(func() -> void:
		if node_data != null:
			chosen.emit(node_data.id))
	_refresh()


## Binds this view to [param data] and places it at the node's map position.
func setup(data: MapNodeData) -> void:
	node_data = data
	name = String(data.id)
	position = data.map_position - size * 0.5
	if is_node_ready():
		_refresh()


## A dark hard-edged plate of [param color] behind the picture, and an outline of it round the caption: for an icon
## that stands in front of a bright drawing (a door's gate).
func set_backing(color: Color) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(18)
	box.anti_aliasing = false
	var plate := Panel.new()
	plate.name = &"Backing"
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_theme_stylebox_override(&"panel", box)
	add_child(plate)
	move_child(plate, 0)
	plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# A rim round the state frame.
	plate.offset_left = -4.0
	plate.offset_top = -4.0
	plate.offset_right = 4.0
	plate.offset_bottom = 4.0
	var caption := get_node(^"%Caption") as Label
	caption.add_theme_color_override(&"font_outline_color", color)
	caption.add_theme_constant_override(&"outline_size", 10)


func set_state(new_state: State) -> void:
	state = new_state
	disabled = state != State.AVAILABLE
	if is_node_ready():
		_refresh()


func _refresh() -> void:
	if node_data == null:
		return
	var kind: int = node_data.kind
	_art.color = KIND_COLORS[kind]
	_art.label_text = "%s\n%s" % [KIND_GLYPHS[kind], node_data.get_kind_label()]
	_art.border_width = 6.0 if node_data.is_final else 3.0
	_frame_style.border_color = FRAME_COLORS[state]
	_frame_style.set_border_width_all(8 if state == State.AVAILABLE or state == State.CURRENT else 4)
	match state:
		State.LOCKED:
			modulate = Color(0.62, 0.62, 0.68)
			_caption.text = ""
		State.AVAILABLE:
			modulate = Color.WHITE
			_caption.text = "GO"
		State.CURRENT:
			modulate = Color.WHITE
			_caption.text = "YOU ARE HERE"
		State.VISITED:
			modulate = Color(0.5, 0.5, 0.55)
			_caption.text = "done"
	_caption.add_theme_color_override(&"font_color", FRAME_COLORS[state].lightened(0.2))
	tooltip_text = node_data.get_kind_label().capitalize()
