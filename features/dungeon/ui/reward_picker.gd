class_name RewardPicker
extends Control
## The cards of a level-up offer and the choice between them: pick one, skip, or reroll (Keen Eye). Bare on purpose:
## it has no background, [LevelReveal] puts it inside the crystal ball and turns its cards over. Reports the choice
## upward with signals; the owner adds the card to the run deck.
##
## An offer is dealt face down and closed ([method deal]), then opened ([method open]); closed, nothing can be chosen.

signal card_chosen(card: CardData)
signal skipped()
## The player spent a free reroll (Keen Eye) on a new offer; the owner pays and deals again.
signal reroll_requested()

const CARD_SCENE: PackedScene = preload("res://features/dungeon/ui/reward_card.tscn")

@onready var _row: HBoxContainer = %Cards
@onready var _buttons: Control = %Buttons
@onready var _skip_button: Button = %SkipButton
@onready var _reroll_button: Button = %RerollButton

var _offer: Array[CardData] = []
var _cards: Array[RewardCard] = []
var _open: bool = false
var _rerolls_left: int = -1
var _skippable: bool = true
var _buttons_tween: Tween


func _ready() -> void:
	_skip_button.pressed.connect(skip)
	_reroll_button.pressed.connect(reroll)
	clear()


## Lays [param cards] face down, in the given order. [param rerolls_left]: free rerolls the run has left (Keen Eye);
## negative hides the Reroll button (the run has no such star). [param skippable] false (the forced first offer)
## hides Skip and Reroll: the player must take a card.
func deal(cards: Array[CardData], rerolls_left: int = -1, skippable: bool = true) -> void:
	clear()
	_offer = cards.duplicate()
	_skippable = skippable
	_rerolls_left = rerolls_left if skippable else -1
	_skip_button.visible = skippable
	_reroll_button.visible = _rerolls_left >= 0
	_reroll_button.text = "Reroll (%d left)" % maxi(rerolls_left, 0)
	for i: int in _offer.size():
		var view: RewardCard = CARD_SCENE.instantiate()
		view.card = _offer[i]
		view.clicked.connect(func(_card: RewardCard) -> void: choose(i))
		_row.add_child(view)
		_cards.append(view)
	show()


## Lets the player choose. [param fade_seconds]: the buttons fade in.
func open(fade_seconds: float = 0.0) -> void:
	_set_open(true)
	if fade_seconds > 0.0:
		_buttons_tween = create_tween()
		_buttons_tween.tween_property(_buttons, ^"modulate:a", 1.0, fade_seconds)
	else:
		_buttons.modulate.a = 1.0


## Shows [param cards] face up and open at once.
func show_offer(cards: Array[CardData], rerolls_left: int = -1, skippable: bool = true) -> void:
	deal(cards, rerolls_left, skippable)
	for view: RewardCard in _cards:
		view.set_face_up(true)
	open()


## Shows the table from further away: [param amount] of its size (1 = near), in the steps the card backs are drawn in.
func set_far(amount: float) -> void:
	var drawn: float = CardBack.drawn_scale(amount)
	pivot_offset = size * 0.5
	scale = Vector2(drawn, drawn)
	for view: RewardCard in _cards:
		view.set_far(drawn)


## Takes every card off the table and hides.
func clear() -> void:
	for view: RewardCard in _cards:
		_row.remove_child(view)
		view.queue_free()
	_cards.clear()
	_offer = []
	_set_open(false)
	_buttons.modulate.a = 0.0
	hide()


## Asks for a new offer (the Reroll button). Does nothing while closed or with no reroll left.
func reroll() -> void:
	if _open and _rerolls_left > 0:
		reroll_requested.emit()


func choose(index: int) -> void:
	if not _open or index < 0 or index >= _offer.size():
		return
	_set_open(false)
	card_chosen.emit(_offer[index])


func skip() -> void:
	if not _open or not _skippable:
		return
	_set_open(false)
	skipped.emit()


func get_offer() -> Array[CardData]:
	return _offer


## False for the forced first offer of the Moonlight onboarding: a card must be taken.
func is_skippable() -> bool:
	return _skippable


func is_open() -> bool:
	return _open


## The cards on the table, left to right.
func get_cards() -> Array[RewardCard]:
	return _cards


func get_buttons() -> Control:
	return _buttons


func _set_open(open_now: bool) -> void:
	_open = open_now
	if _buttons_tween != null:
		_buttons_tween.kill()
	# Closed, the buttons let the pointer through: what is behind them decides.
	_skip_button.mouse_filter = Control.MOUSE_FILTER_STOP if open_now else Control.MOUSE_FILTER_IGNORE
	_reroll_button.mouse_filter = _skip_button.mouse_filter
	_skip_button.disabled = not open_now
	_reroll_button.disabled = not open_now or _rerolls_left <= 0
	for view: RewardCard in _cards:
		view.set_open(open_now)
