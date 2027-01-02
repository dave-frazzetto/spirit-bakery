class_name PileViewer
extends Control
## Full-screen overlay listing the cards of the draw or discard pile. The caller decides the order
## (the draw pile is shown unordered so the next card is not revealed).

signal closed

const CARD_SCENE: PackedScene = preload("res://core/ui/card_view.tscn")

## Pixels left and right of the panel that stay free, so nothing lies under the pause button and the save cauldron.
const SIDE_ROOM := 128.0

@onready var _title: Label = %TitleLabel
@onready var _grid: GridContainer = %Grid
@onready var _close_button: Button = %CloseButton
@onready var _empty_label: Label = %EmptyLabel


func _ready() -> void:
	_close_button.pressed.connect(close)
	visible = false


func open(title: String, cards: Array[CardData]) -> void:
	for child: Node in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	_title.text = "%s (%d)" % [title, cards.size()]
	_empty_label.visible = cards.is_empty()
	# As many cards side by side as the screen has room for, the frame and the scroll bar counted.
	var gap: float = _grid.get_theme_constant(&"h_separation")
	_grid.columns = maxi(1, floori((size.x - 2.0 * SIDE_ROOM - 100.0 + gap) / (CardView.SIZE.x + gap)))
	for card: CardData in cards:
		var view: CardView = CARD_SCENE.instantiate()
		view.card = card
		_grid.add_child(view)
	visible = true


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func get_card_count() -> int:
	return _grid.get_child_count()


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
		close()
