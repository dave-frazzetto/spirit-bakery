class_name RewardPicker
extends Control
## "Pick one of three" overlay shown after a won combat (SDD 7.11). Reports the
## choice upward with signals; the owner adds the card to the run deck.

signal card_chosen(card: CardData)
signal skipped()
## The player spent a free reroll (Keen Eye) on a new offer; the owner pays and calls [method show_offer] again.
signal reroll_requested()

@onready var _picker: DeckPicker = %Picker
@onready var _skip_button: Button = %SkipButton
@onready var _reroll_button: Button = %RerollButton

var _offer: Array[CardData] = []


func _ready() -> void:
	_picker.card_picked.connect(func(index: int, _card: CardData) -> void: choose(index))
	_skip_button.pressed.connect(skip)
	_reroll_button.pressed.connect(reroll)


## Shows the overlay with [param cards] to choose from. [param rerolls_left]: free rerolls the run has left (Keen Eye);
## negative hides the Reroll button (the run has no such star).
func show_offer(cards: Array[CardData], rerolls_left: int = -1) -> void:
	_offer = cards.duplicate()
	_picker.set_cards(_offer)
	_reroll_button.visible = rerolls_left >= 0
	_reroll_button.disabled = rerolls_left <= 0
	_reroll_button.text = "Reroll (%d left)" % maxi(rerolls_left, 0)
	show()


## Asks for a new offer (the Reroll button). Does nothing while hidden or with no reroll left.
func reroll() -> void:
	if visible and _reroll_button.visible and not _reroll_button.disabled:
		reroll_requested.emit()


func choose(index: int) -> void:
	if not visible or index < 0 or index >= _offer.size():
		return
	hide()
	card_chosen.emit(_offer[index])


func skip() -> void:
	if not visible:
		return
	hide()
	skipped.emit()


func get_offer() -> Array[CardData]:
	return _offer
