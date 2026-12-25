class_name CauldronScene
extends PerkScene
## Cauldron perk (SDD 8.4): two slots, a first and a second card. The new card does both effects (first, then second)
## for the sum of their costs and the two cards stay in the deck. Live preview, swap the order, confirm once.
## The picking rules live in [CauldronSession].

@onready var _picker: DeckPicker = %DeckPicker
@onready var _first_card: CardView = %FirstCard
@onready var _second_card: CardView = %SecondCard
@onready var _preview_card: CardView = %PreviewCard
@onready var _first_title: Label = %FirstTitle
@onready var _second_title: Label = %SecondTitle
@onready var _first_clear_button: Button = %FirstClearButton
@onready var _second_clear_button: Button = %SecondClearButton
@onready var _swap_button: Button = %SwapButton
@onready var _confirm_button: Button = %ConfirmButton
@onready var _leave_button: Button = %LeaveButton
@onready var _status_label: Label = %StatusLabel

# Onboarding: cauldron_instructions (data/onboarding/catalogue.tres)
## Shown when the run deck holds no two single-colour cards of different colours: nothing to brew, leaving works.
const NO_PAIR_TEXT := "No two single-colour cards of different colours to brew"
const NO_PARTNER_TEXT := "No single-colour card of a different colour pairs with this one: take it out to pick another."

var session: CauldronSession
var _created: CardData


func _setup() -> void:
	session = CauldronSession.new(run)
	_picker.card_picked.connect(func(index: int, _card: CardData) -> void: pick_card(index))
	_first_card.clicked.connect(func(_view: CardView) -> void: _select(CauldronSession.Slot.FIRST))
	_second_card.clicked.connect(func(_view: CardView) -> void: _select(CauldronSession.Slot.SECOND))
	_first_clear_button.pressed.connect(func() -> void: _clear(CauldronSession.Slot.FIRST))
	_second_clear_button.pressed.connect(func() -> void: _clear(CauldronSession.Slot.SECOND))
	_swap_button.pressed.connect(swap)
	_confirm_button.pressed.connect(confirm)
	_leave_button.pressed.connect(leave)
	_refresh()


func pick_card(index: int) -> void:
	session.pick(index)
	_refresh()


func swap() -> void:
	session.swap_slots()
	_refresh()


## Merges the two chosen cards. Returns the new card, or null if not possible.
func confirm() -> CardData:
	if is_used():
		return null
	var merged: CardData = session.confirm()
	if merged == null:
		return null
	mark_used()
	_created = merged
	_refresh()
	return merged


func _select(slot: CauldronSession.Slot) -> void:
	session.select_slot(slot)
	_refresh()


func _clear(slot: CauldronSession.Slot) -> void:
	session.clear_slot(slot)
	_refresh()


func _refresh() -> void:
	var finished: bool = session.confirmed
	var disabled: Array[int] = []
	var reasons: Dictionary[int, String] = {}
	if finished or not session.can_merge():
		for i: int in run.deck.size():
			disabled.append(i)
	else:
		for i: int in run.deck.size():
			if not session.is_pickable(i):
				disabled.append(i)
				var reason: String = session.block_reason(i)
				if not reason.is_empty():
					reasons[i] = reason
	_picker.set_cards(run.deck, disabled, reasons)
	_picker.set_selected(session.get_selected_indices())
	_picker.title = "Your deck (%d cards)" % run.deck.size()
	_first_card.card = session.get_first_card()
	_second_card.card = session.get_second_card()
	_first_card.selected = not finished and session.active_slot == CauldronSession.Slot.FIRST
	_second_card.selected = not finished and session.active_slot == CauldronSession.Slot.SECOND
	_preview_card.card = _created if finished else session.preview()
	_first_clear_button.disabled = finished or session.first_index < 0
	_second_clear_button.disabled = finished or session.second_index < 0
	_swap_button.disabled = finished or not session.is_ready()
	_confirm_button.disabled = finished or not session.is_ready()
	if finished:
		_status_label.text = "The cauldron bubbles... %s was brewed." % _created.display_name
	elif not run.can_merge():
		_status_label.text = NO_PAIR_TEXT
	elif not session.is_ready() and not session.partner_has_match():
		_status_label.text = NO_PARTNER_TEXT
	elif not session.is_ready():
		_status_label.text = ("Tap" if InputMode.is_touch() else "Click") + " a card in your deck to fill the highlighted slot (the first card's effects happen first). Only single-colour cards, and the two must be of different colours."
	else:
		_status_label.text = "Looks good? Both cards stay; the new card joins your deck."
