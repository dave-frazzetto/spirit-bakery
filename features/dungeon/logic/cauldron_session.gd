class_name CauldronSession
extends RefCounted
## The cauldron's two-slot picking state (SDD 8.4: a first and a second card), separate from the scene so it
## can be unit tested. Slots hold INDICES into the run deck, because a deck may
## contain the same card resource several times.

enum Slot { FIRST, SECOND }

# Onboarding: cauldron_instructions (data/onboarding/catalogue.tres)
## Why a deck card cannot join the card already in the other slot ([method block_reason]).
const REASON_SAME_TYPE := "Needs a different kind"
## Why the cauldron refuses a card outright ([method block_reason]): only cards of a single kind go in (ADR
## card-colours-show-utility-halves-and-linkers-are-their-own-pink-kind).
const REASON_DOUBLE := "Already a double kind"
const REASON_LINKER := "Linkers cannot be brewed"
const REASON_LEGENDARY := "Legendary cards cannot be brewed"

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


## Whether the deck card at [param index] may be clicked: a card already in a slot (to take it out), or a card the
## cauldron accepts ([method CardMerger.can_merge_card]) that pairs with the card in the other slot
## ([method CardMerger.can_pair]); with both slots empty every accepted card.
func is_pickable(index: int) -> bool:
	if index < 0 or index >= run.deck.size():
		return false
	if index == first_index or index == second_index:
		return true
	var card: CardData = run.deck[index]
	if not CardMerger.can_merge_card(card):
		return false
	var partner: CardData = partner_card()
	return partner == null or CardMerger.can_pair(card, partner)


## The card the next pick must pair with: the one in the slot the pick does not fill (null when it is empty).
func partner_card() -> CardData:
	return get_second_card() if active_slot == Slot.FIRST else get_first_card()


## Whether the next pick has a card to take: false when a card sits in the other slot and no other deck card pairs
## with it (take it out to pick another).
func partner_has_match() -> bool:
	if partner_card() == null:
		return true
	for i: int in run.deck.size():
		if i != first_index and i != second_index and is_pickable(i):
			return true
	return false


## Why the deck card at [param index] cannot be picked, for its tooltip: why the cauldron refuses it outright (a
## Legendary, a Linker, a double kind), else [constant REASON_SAME_TYPE] when only its type stops it, else ""
## (pickable).
func block_reason(index: int) -> String:
	if is_pickable(index) or index < 0 or index >= run.deck.size():
		return ""
	var card: CardData = run.deck[index]
	if CardMerger.can_merge_card(card):
		return REASON_SAME_TYPE
	if card == null:
		return ""
	if card.rarity == CardData.Rarity.LEGENDARY:
		return REASON_LEGENDARY
	var role: CardKindPalette.Role = CardKindPalette.role_of(card)
	if card.kind == CardData.Kind.LINKER or role == CardKindPalette.Role.LINK:
		return REASON_LINKER
	if not CardKindPalette.is_single_colour(role):
		return REASON_DOUBLE
	return ""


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
	return can_merge() and first_index >= 0 and second_index >= 0 and first_index != second_index \
			and CardMerger.can_pair(get_first_card(), get_second_card())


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
