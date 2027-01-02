class_name RewardCard
extends Control
## One card of a level-up offer: a [CardView] with a back, lying face down or face up in its slot. Everything that
## moves is the "Turn" node, so the slot keeps its place in the row. Its sides are drawn one z step up, so the glow of
## one card never lies over its neighbour. Closed, it ignores the pointer.

signal clicked(card: RewardCard)

const HALO_GAP := 40.0

## Size of the card: 1 is [constant CardView.SIZE].
@export_range(0.5, 2.0, 0.05) var card_scale: float = 1.15

@onready var _turn: Control = %Turn
@onready var _back: CardBack = %Back
@onready var _rim: GlowFx = %Rim
@onready var _halo: GlowFx = %Halo
@onready var _face: CardView = %Face

var card: CardData
## It can be picked, hovered and inspected now.
var _open: bool = false
var _glow: float = 0.0
var _rim_color: Color
var _halo_color: Color
var _pulse: float = 0.0


func _ready() -> void:
	var full: Vector2 = CardView.SIZE * card_scale
	custom_minimum_size = full
	_turn.size = full
	_turn.pivot_offset = full * 0.5
	_back.size = CardBack.full_size()
	_back.position = (full - _back.size) * 0.5
	_rim.fit_around(full)
	# The halo peaks outside the rim, so their two colours do not add up to white.
	_halo.fit_around(full + Vector2.ONE * HALO_GAP * 2.0, -Vector2.ONE * HALO_GAP)
	_show_glow(0.0)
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


## The scale the card is shown at while it is far away (see [method CardBack.drawn_scale]).
func set_far(amount: float) -> void:
	_back.set_far(amount)


## Where the back lies on screen.
func get_back_rect() -> Rect2:
	return _back.get_global_rect()


## The node to move, turn and fade; its slot stays where it is.
func get_turn() -> Control:
	return _turn


## Adds a horizontal turn to the other side to [param tween]: the width shrinks to nothing, the side swaps, and it
## grows back. [param on_shown] runs the moment the new side shows.
func add_flip(tween: Tween, seconds: float, on_shown: Callable = Callable()) -> void:
	tween.tween_method(_pose_flip, 1.0, 0.0, seconds * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_callback(set_face_up.bind(true))
	if on_shown.is_valid():
		tween.tween_callback(on_shown)
	tween.tween_method(_pose_flip, 0.0, 1.0, seconds * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## [param width] of the turning card shows (1 = it lies flat). The back loses whole drawn columns; the face, whose text is
## not pixel art, is squeezed by whole drawn pixels.
func _pose_flip(width: float) -> void:
	_back.set_width(width)
	var step: float = LevelRevealSettings.PIXEL * 2.0 / _turn.size.x
	_face.scale.x = card_scale * (1.0 if width >= 1.0 else snappedf(width, step))
	_face.position.x = (_turn.size.x - CardView.SIZE.x * _face.scale.x) * 0.5


## Adds a shake to [param tween], by whole drawn pixels; its strength (drawn pixels) goes from [param from] to [param to].
func add_shake(tween: Tween, seconds: float, from: float, to: float) -> void:
	tween.tween_method(_pose_shake.bind(seconds, from, to), 0.0, 1.0, seconds)
	tween.tween_callback(_pose_shake.bind(0.0, 0.0, 0.0, 0.0))


func _pose_shake(progress: float, seconds: float, from: float, to: float) -> void:
	var time: float = progress * seconds
	var strength: float = lerpf(from, to, progress * progress) * minf(1.0, time * 12.0)
	_turn.position = (Vector2(sin(time * 59.0), cos(time * 51.0) * 0.5) * strength).round() * LevelRevealSettings.PIXEL


## The shader of the glow, for the warm-up.
func get_glow_material() -> Material:
	return _rim.material


## Fades in a glow around the card: a tight [param rim] and a wide [param halo] outside it.
func glow(rim: Color, halo: Color, strength: float, pulse: float, seconds: float) -> void:
	_rim_color = rim
	_halo_color = halo
	_pulse = pulse
	create_tween().tween_method(_show_glow, 0.0, strength, seconds)


## Fades the glow out with the card (a shader glow does not follow the card's own fade).
func add_glow_out(tween: Tween, seconds: float) -> PropertyTweener:
	return tween.tween_property(self, ^"glow_strength", 0.0, seconds)


var glow_strength: float:
	get:
		return _glow
	set(value):
		_show_glow(value)


func _show_glow(strength: float) -> void:
	_glow = strength
	_rim.visible = strength > 0.0
	_halo.visible = strength > 0.0
	_rim.set_look(_rim_color, strength, _pulse)
	_halo.set_look(_halo_color, strength * 0.45, _pulse)
