class_name CauldronSession
extends RefCounted
## The cauldron's two-slot picking state (SDD 8.4: a first and a second card), separate from the scene so it
## can be unit tested. Slots hold INDICES into the run deck, because a deck may
## contain the same card resource several times.

enum Slot { FIRST, SECOND }

var run: RunState
var first_index: int = -1
var second_index: int = -1
## The slot the next picked card goes into.
var active_slot: Slot = Slot.FIRST
var confirmed: bool = false


func _init(run_state: RunState) -> void:
	run = run_state


func can_merge() -> bool:
	return not confirmed and run.can_merge()


## Click on deck card [param index]: picking a card that already sits in a slot
## takes it out again; otherwise it fills the active slot. A card index can never
## be in both slots.
func pick(index: int) -> void:
	if not can_merge() or not is_pickable(index):
		return
	if index == first_index:
		first_index = -1
		active_slot = Slot.FIRST
		return
	if index == second_index:
		second_index = -1
		active_slot = Slot.SECOND
		return
	_set_slot(active_slot, index)
	active_slot = _first_empty_slot(active_slot)


## Whether the deck card at [param index] may go into a slot (see [method CardMerger.can_merge_card]).
func is_pickable(index: int) -> bool:
	return index >= 0 and index < run.deck.size() and CardMerger.can_merge_card(run.deck[index])


func clear_slot(slot: Slot) -> void:
	if slot == Slot.FIRST:
		first_index = -1
	else:
		second_index = -1
	active_slot = slot


func select_slot(slot: Slot) -> void:
	active_slot = slot


func swap_slots() -> void:
	var tmp: int = first_index
	first_index = second_index
	second_index = tmp


func is_ready() -> bool:
	return can_merge() and first_index >= 0 and second_index >= 0 and first_index != second_index


func get_first_card() -> CardData:
	return run.deck[first_index] if first_index >= 0 and first_index < run.deck.size() else null


func get_second_card() -> CardData:
	return run.deck[second_index] if second_index >= 0 and second_index < run.deck.size() else null


## The card the merge would create (null until both slots are filled).
func preview() -> CardData:
	if not is_ready():
		return null
	return CardMerger.merge(get_first_card(), get_second_card())


## Adds the merged card to the run deck; the two source cards stay. Only once.
func confirm() -> CardData:
	if not is_ready():
		return null
	var merged: CardData = preview()
	run.add_card(merged)
	confirmed = true
	first_index = -1
	second_index = -1
	return merged


func get_selected_indices() -> Array[int]:
	var picked: Array[int] = []
	if first_index >= 0:
		picked.append(first_index)
	if second_index >= 0:
		picked.append(second_index)
	return picked


func _set_slot(slot: Slot, index: int) -> void:
	if slot == Slot.FIRST:
		first_index = index
	else:
		second_index = index


## After filling [param filled], the next empty slot (or the same one when both are full).
func _first_empty_slot(filled: Slot) -> Slot:
	var other: Slot = Slot.SECOND if filled == Slot.FIRST else Slot.FIRST
	var other_index: int = second_index if other == Slot.SECOND else first_index
	return other if other_index < 0 else filled
