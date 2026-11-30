class_name SequenceTracker
extends RefCounted
## The ordered sequence of entries (SDD 7.3, 7.4, 11.1). Pure list logic.
##
## - Player entries must cost strictly more than the previous PLAYER entry; enemy entries have no cost
##   and do not affect the order.
## - A card that does not fit BREAKS the sequence: every entry (enemy ones too) is cleared and the card
##   starts a new one.
## - Enemy entries vanish when their owner dies.
## - [member timing] is the single setting that decides when the sequence replays.

var entries: Array[SequenceEntry] = []
var timing: CombatSettings.Timing = CombatSettings.Timing.PLAYER_ADDS_REPLAY


func _init(replay_timing: CombatSettings.Timing = CombatSettings.Timing.PLAYER_ADDS_REPLAY) -> void:
	timing = replay_timing


## Cost of the last player entry, or -1 when there is none (any card then fits).
func last_player_cost() -> int:
	for i: int in range(entries.size() - 1, -1, -1):
		if not entries[i].is_enemy():
			return entries[i].cost
	return -1


func would_extend(cost: int) -> bool:
	return cost > last_player_cost()


## Clears everything. Returns the removed entries.
func break_sequence() -> Array[SequenceEntry]:
	var removed: Array[SequenceEntry] = entries.duplicate()
	entries.clear()
	return removed


func add(entry: SequenceEntry) -> int:
	entries.append(entry)
	return entries.size() - 1


## Removes every entry owned by [param owner] (a dead enemy). Returns the removed entries.
func remove_owner(owner: Combatant) -> Array[SequenceEntry]:
	var removed: Array[SequenceEntry] = []
	var kept: Array[SequenceEntry] = []
	for entry: SequenceEntry in entries:
		if entry.owner == owner:
			removed.append(entry)
		else:
			kept.append(entry)
	entries = kept
	return removed


## Whether adding [param entry] replays the whole sequence (otherwise only the new entry resolves, once).
func replays_on_add(entry: SequenceEntry) -> bool:
	if not entry.is_enemy():
		return true
	return timing == CombatSettings.Timing.ALL_ADDS_REPLAY


func index_of(entry: SequenceEntry) -> int:
	return entries.find(entry)
