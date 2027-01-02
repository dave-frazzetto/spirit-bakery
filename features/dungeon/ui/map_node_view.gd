class_name MapNodeView
extends Button
## One room on the dungeon map: the drawing of its kind and its name on a wooden plate, with a golden ring when it can be
## entered or the witch is in it. Presents state only; the map decides what a click means and listens to [signal chosen].

signal chosen(node_id: StringName)

enum State { LOCKED, AVAILABLE, CURRENT, VISITED }

## The drawing of each [enum MapNodeData.Kind] (the small icons of the UI set).
const KIND_ICONS: Array[Texture2D] = [
	preload("res://data/ui/ui_set/icons/room_start.tres"),
	preload("res://data/ui/ui_set/icons/room_cauldron.tres"),
	preload("res://data/ui/ui_set/icons/room_campfire.tres"),
	preload("res://data/ui/ui_set/icons/room_altar.tres"),
	preload("res://data/ui/ui_set/icons/room_shop.tres"),
	preload("res://data/ui/ui_set/icons/room_miniboss.tres"),
]
const FINAL_ICON: Texture2D = preload("res://data/ui/ui_set/icons/room_final.tres")
const CAPTIONS: Dictionary[State, String] = {
	State.LOCKED: "", State.AVAILABLE: "GO", State.CURRENT: "YOU ARE HERE", State.VISITED: "done",
}

var node_data: MapNodeData
var state: State = State.LOCKED

@onready var _plate: Panel = %Plate
@onready var _icon: TextureRect = %Icon
@onready var _kind_label: Label = %KindLabel
@onready var _ring: Panel = %Ring
@onready var _caption: Label = %Caption


func _ready() -> void:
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


## Turns the view into a node of the overview map: [param side] pixels wide and high, with the caption beside the plate, as
## the links run up and down through the space above and below it.
func set_as_map_node(side: float) -> void:
	custom_minimum_size = Vector2(side, side)
	size = custom_minimum_size
	(get_node(^"%Caption") as Label).show()


## Without its plate only the drawing and its name are left: a closed gate shows round them.
func set_plate_visible(shown: bool) -> void:
	_plate.visible = shown


func set_state(new_state: State) -> void:
	state = new_state
	disabled = state != State.AVAILABLE
	if is_node_ready():
		_refresh()


func _refresh() -> void:
	if node_data == null:
		return
	_icon.texture = FINAL_ICON if node_data.is_final else KIND_ICONS[node_data.kind]
	_kind_label.text = node_data.get_kind_label()
	_ring.visible = state == State.AVAILABLE or state == State.CURRENT
	_caption.text = CAPTIONS[state]
	match state:
		State.LOCKED:
			modulate = Color(0.62, 0.62, 0.68)
		State.VISITED:
			modulate = Color(0.5, 0.5, 0.55)
		_:
			modulate = Color.WHITE
	tooltip_text = node_data.get_kind_label().capitalize()
