class_name RewardPicker
extends Control
## "Pick one of three" overlay shown after a won combat (SDD 7.11). Reports the
## choice upward with signals; the owner adds the card to the run deck.

signal card_chosen(card: CardData)
signal skipped()

@onready var _picker: DeckPicker = %Picker
@onready var _skip_button: Button = %SkipButton

var _offer: Array[CardData] = []


func _ready() -> void:
	_picker.card_picked.connect(func(index: int, _card: CardData) -> void: choose(index))
	_skip_button.pressed.connect(skip)


## Shows the overlay with [param cards] to choose from.
func show_offer(cards: Array[CardData]) -> void:
	_offer = cards.duplicate()
	_picker.set_cards(_offer)
	show()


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
