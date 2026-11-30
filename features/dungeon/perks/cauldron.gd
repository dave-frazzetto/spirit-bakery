class_name CauldronScene
extends PerkScene
## Cauldron perk (SDD 8.4): two slots, one card gives the EFFECT, the other the
## mana COST and SACRIFICE value. Live preview, swap until happy, confirm once.
## The picking rules live in [CauldronSession].

@onready var _picker: DeckPicker = %DeckPicker
@onready var _effect_card: CardView = %EffectCard
@onready var _cost_card: CardView = %CostCard
@onready var _preview_card: CardView = %PreviewCard
@onready var _effect_title: Label = %EffectTitle
@onready var _cost_title: Label = %CostTitle
@onready var _effect_clear_button: Button = %EffectClearButton
@onready var _cost_clear_button: Button = %CostClearButton
@onready var _swap_button: Button = %SwapButton
@onready var _confirm_button: Button = %ConfirmButton
@onready var _leave_button: Button = %LeaveButton
@onready var _status_label: Label = %StatusLabel

var session: CauldronSession
var _created: CardData


func _setup() -> void:
	session = CauldronSession.new(run)
	_picker.card_picked.connect(func(index: int, _card: CardData) -> void: pick_card(index))
	_effect_card.clicked.connect(func(_view: CardView) -> void: _select(CauldronSession.Slot.EFFECT))
	_cost_card.clicked.connect(func(_view: CardView) -> void: _select(CauldronSession.Slot.COST))
	_effect_clear_button.pressed.connect(func() -> void: _clear(CauldronSession.Slot.EFFECT))
	_cost_clear_button.pressed.connect(func() -> void: _clear(CauldronSession.Slot.COST))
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
	if finished or not session.can_merge():
		for i: int in run.deck.size():
			disabled.append(i)
	_picker.set_cards(run.deck, disabled)
	_picker.set_selected(session.get_selected_indices())
	_picker.title = "Your deck (%d cards)" % run.deck.size()
	_effect_card.card = session.get_effect_card()
	_cost_card.card = session.get_cost_card()
	_effect_card.selected = not finished and session.active_slot == CauldronSession.Slot.EFFECT
	_cost_card.selected = not finished and session.active_slot == CauldronSession.Slot.COST
	_preview_card.card = _created if finished else session.preview()
	_effect_clear_button.disabled = finished or session.effect_index < 0
	_cost_clear_button.disabled = finished or session.cost_index < 0
	_swap_button.disabled = finished or not session.is_ready()
	_confirm_button.disabled = finished or not session.is_ready()
	if finished:
		_status_label.text = "The cauldron bubbles... %s was brewed." % _created.display_name
	elif not run.can_merge():
		_status_label.text = "You need at least two cards to brew a new one."
	elif not session.is_ready():
		_status_label.text = "Click a card in your deck to fill the highlighted slot."
	else:
		_status_label.text = "Looks good? Confirm consumes both cards."
