class_name RewardCard
extends Control
## One card of a level-up offer: a [CardView] with a back, lying face down or face up in its slot. Everything that
## moves is the "Turn" node, so the slot keeps its place in the row. Closed, it ignores the pointer.

signal clicked(card: RewardCard)

## Size of the card: 1 is [constant CardView.SIZE].
@export_range(0.5, 2.0, 0.05) var card_scale: float = 1.15

@onready var _turn: Control = %Turn
@onready var _back: Control = %Back
@onready var _face: CardView = %Face

var card: CardData
## It can be picked, hovered and inspected now.
var _open: bool = false


func _ready() -> void:
	var full: Vector2 = CardView.SIZE * card_scale
	custom_minimum_size = full
	_turn.size = full
	_turn.pivot_offset = full * 0.5
	_back.size = full
	_face.size = CardView.SIZE
	_face.scale = Vector2(card_scale, card_scale)
	_face.card = card
	_face.clicked.connect(func(_view: CardView) -> void: clicked.emit(self))
	set_face_up(false)
	set_open(false)


func set_face_up(up: bool) -> void:
	_face.visible = up
	_back.visible = not up


func is_face_up() -> bool:
	return _face.visible


func set_open(open: bool) -> void:
	_open = open
	# The card's own filter per input mode: STOP for the mouse, PASS for a finger (CardView swaps between the two).
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if open:
		_face.mouse_filter = Control.MOUSE_FILTER_PASS if InputMode.is_touch() else Control.MOUSE_FILTER_STOP


func is_open() -> bool:
	return _open


## The node to move, turn and fade; its slot stays where it is.
func get_turn() -> Control:
	return _turn


## Adds a horizontal turn to the other side to [param tween]: the width shrinks to nothing, the side swaps, and it
## grows back.
func add_flip(tween: Tween, seconds: float, up: bool = true) -> void:
	tween.tween_property(_turn, ^"scale:x", 0.0, seconds * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_callback(set_face_up.bind(up))
	tween.tween_property(_turn, ^"scale:x", 1.0, seconds * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
