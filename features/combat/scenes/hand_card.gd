class_name HandCard
extends Control
## One card in the hand. Wraps a [CardView]; reports a press (start of a drag) and a double click (play)
## upward. It never acts on the card. Hovering lifts the card.

signal pressed(hand_card: HandCard)
signal double_clicked(hand_card: HandCard)

## How far (pixels) the card lifts while hovered.
@export_range(0, 100) var hover_lift: float = 36.0

@onready var _view: CardView = %CardView

## Position in the hand (kept up to date by the combat scene).
var index: int = -1
var card: CardData


func _ready() -> void:
	custom_minimum_size = CardView.SIZE
	_view.clicked.connect(func(_v: CardView) -> void: pressed.emit(self))
	_view.double_clicked.connect(func(_v: CardView) -> void: double_clicked.emit(self))
	_view.hovered_changed.connect(_on_hover_changed)
	_view.card = card


func bind(hand_index: int, data: CardData) -> void:
	index = hand_index
	card = data
	if is_node_ready():
		_view.card = data


## Dimmed look for cards that cannot be afforded right now.
func set_affordable(affordable: bool) -> void:
	_view.dimmed = not affordable


## Greys the card while it is being dragged (its ghost follows the pointer).
func set_dragging(dragging: bool) -> void:
	modulate = Color(1, 1, 1, 0.3) if dragging else Color.WHITE


func _on_hover_changed(_v: CardView, hovered: bool) -> void:
	z_index = 5 if hovered else 0
	_view.position.y = -hover_lift if hovered else 0.0
