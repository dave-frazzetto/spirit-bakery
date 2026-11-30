class_name ActionQueue
extends RefCounted
## FIFO of pending effect resolutions (SDD 7.6). Played cards and replays push their effects here and the
## engine processes them one at a time, in order, so chained results stay predictable.


class Item:
	extends RefCounted
	var entry: SequenceEntry
	## Null marks an entry with no effects (it still gets an activation).
	var effect: CardEffect


var _items: Array[Item] = []


func push(entry: SequenceEntry, effect: CardEffect) -> void:
	var item := Item.new()
	item.entry = entry
	item.effect = effect
	_items.append(item)


## Queues every effect of [param entry], in order.
func push_entry(entry: SequenceEntry) -> void:
	var effects: Array[CardEffect] = entry.effects()
	if effects.is_empty():
		push(entry, null)
		return
	for effect: CardEffect in effects:
		push(entry, effect)


func pop() -> Item:
	return _items.pop_front()


func is_empty() -> bool:
	return _items.is_empty()


func clear() -> void:
	_items.clear()
