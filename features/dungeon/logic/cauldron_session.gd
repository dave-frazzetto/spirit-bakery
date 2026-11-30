class_name CauldronSession
extends RefCounted
## The cauldron's two-slot picking state (SDD 8.4), separate from the scene so it
## can be unit tested. Slots hold INDICES into the run deck, because a deck may
## contain the same card resource several times.

enum Slot { EFFECT, COST }

var run: RunState
var effect_index: int = -1
var cost_index: int = -1
## The slot the next picked card goes into.
var active_slot: Slot = Slot.EFFECT
var confirmed: bool = false


func _init(run_state: RunState) -> void:
	run = run_state


func can_merge() -> bool:
	return not confirmed and run.can_merge()


## Click on deck card [param index]: picking a card that already sits in a slot
## takes it out again; otherwise it fills the active slot. A card index can never
## be in both slots.
func pick(index: int) -> void:
	if not can_merge() or index < 0 or index >= run.deck.size():
		return
	if index == effect_index:
		effect_index = -1
		active_slot = Slot.EFFECT
		return
	if index == cost_index:
		cost_index = -1
		active_slot = Slot.COST
		return
	_set_slot(active_slot, index)
	active_slot = _first_empty_slot(active_slot)


func clear_slot(slot: Slot) -> void:
	if slot == Slot.EFFECT:
		effect_index = -1
	else:
		cost_index = -1
	active_slot = slot


func select_slot(slot: Slot) -> void:
	active_slot = slot


func swap_slots() -> void:
	var tmp: int = effect_index
	effect_index = cost_index
	cost_index = tmp


func is_ready() -> bool:
	return can_merge() and effect_index >= 0 and cost_index >= 0 and effect_index != cost_index


func get_effect_card() -> CardData:
	return run.deck[effect_index] if effect_index >= 0 and effect_index < run.deck.size() else null


func get_cost_card() -> CardData:
	return run.deck[cost_index] if cost_index >= 0 and cost_index < run.deck.size() else null


## The card the merge would create (null until both slots are filled).
func preview() -> CardData:
	if not is_ready():
		return null
	return CardMerger.merge(get_effect_card(), get_cost_card())


## Consumes both cards from the run deck and adds the merged card. Only once.
func confirm() -> CardData:
	if not is_ready():
		return null
	var merged: CardData = preview()
	if not run.replace_cards(effect_index, cost_index, merged):
		return null
	confirmed = true
	effect_index = -1
	cost_index = -1
	return merged


func get_selected_indices() -> Array[int]:
	var picked: Array[int] = []
	if effect_index >= 0:
		picked.append(effect_index)
	if cost_index >= 0:
		picked.append(cost_index)
	return picked


func _set_slot(slot: Slot, index: int) -> void:
	if slot == Slot.EFFECT:
		effect_index = index
	else:
		cost_index = index


## After filling [param filled], the next empty slot (or the same one when both are full).
func _first_empty_slot(filled: Slot) -> Slot:
	var other: Slot = Slot.COST if filled == Slot.EFFECT else Slot.EFFECT
	var other_index: int = cost_index if other == Slot.COST else effect_index
	return other if other_index < 0 else filled
