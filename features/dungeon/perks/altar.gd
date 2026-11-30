class_name AltarScene
extends PerkScene
## Sacrifice altar perk (SDD 8.4): pick one card, confirm, and it is removed from
## the run deck for good. Once per visit; the last card can never be sacrificed.

@onready var _picker: DeckPicker = %DeckPicker
@onready var _confirm_panel: Control = %ConfirmPanel
@onready var _confirm_label: Label = %ConfirmLabel
@onready var _confirm_button: Button = %ConfirmButton
@onready var _cancel_button: Button = %CancelButton
@onready var _leave_button: Button = %LeaveButton
@onready var _message_label: Label = %MessageLabel

## Deck index waiting for confirmation, -1 when none.
var pending_index: int = -1


func _setup() -> void:
	_picker.card_picked.connect(func(index: int, _card: CardData) -> void: select_card(index))
	_confirm_button.pressed.connect(confirm)
	_cancel_button.pressed.connect(cancel)
	_leave_button.pressed.connect(leave)
	_refresh()


## Asks for confirmation to sacrifice the card at [param index].
func select_card(index: int) -> void:
	if is_used() or not run.can_remove_card() or index < 0 or index >= run.deck.size():
		return
	pending_index = index
	_refresh()


func cancel() -> void:
	pending_index = -1
	_refresh()


## Removes the pending card from the run deck. Returns false if nothing happened.
func confirm() -> bool:
	if pending_index < 0 or is_used():
		return false
	var card: CardData = run.deck[pending_index]
	if not run.remove_card_at(pending_index):
		return false
	mark_used()
	pending_index = -1
	_message_label.text = "The altar accepts %s. It is gone forever." % card.display_name
	_refresh()
	return true


func _refresh() -> void:
	var disabled: Array[int] = []
	if is_used() or not run.can_remove_card():
		for i: int in run.deck.size():
			disabled.append(i)
	_picker.set_cards(run.deck, disabled)
	if pending_index >= 0:
		_picker.set_selected([pending_index])
	_picker.title = "Pick a card to sacrifice"
	_confirm_panel.visible = pending_index >= 0
	if pending_index >= 0:
		_confirm_label.text = "Sacrifice %s?\nThis cannot be undone." % run.deck[pending_index].display_name
	if is_used():
		_picker.title = "The altar is sated"
	elif not run.can_remove_card():
		_picker.title = "Nothing to give"
		_message_label.text = "The altar refuses: you must keep at least %d card%s." % [run.min_deck_size, "" if run.min_deck_size == 1 else "s"]
	elif pending_index < 0:
		_message_label.text = "Blood trickles from the stone. Choose a card to offer."
