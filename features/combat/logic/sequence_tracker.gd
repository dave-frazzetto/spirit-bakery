class_name SequenceTracker
extends RefCounted
## The ordered sequence of entries (SDD 7.3, 7.4, 11.1). Pure list logic.
##
## - The PLAYER entries must form a combination (PRD sequence-combinations): ascending cost, descending
##   cost, same cost or same colour (card kind). A card extends when the player entries plus it still match
##   at least one allowed combination, so the set narrows as the sequence grows. Enemy entries have no cost
##   or colour and are ignored.
## - A card that does not fit BREAKS the sequence: every entry (enemy ones too) is cleared and the card
##   starts a new one.
## - Enemy entries vanish when their owner dies.
## - [member timing] is the single setting that decides when the sequence replays.

enum Combination {
	ASCENDING, ## Each player card costs strictly more than the previous one.
	DESCENDING, ## Each player card costs strictly less than the previous one.
	SAME_COST, ## Every player card has the same cost.
	SAME_KIND, ## Every player card has the same colour ([member CardData.kind]).
}

const ALL_COMBINATIONS: Array[Combination] = [
	Combination.ASCENDING, Combination.DESCENDING, Combination.SAME_COST, Combination.SAME_KIND,
]

var entries: Array[SequenceEntry] = []
var timing: CombatSettings.Timing = CombatSettings.Timing.PLAYER_ADDS_REPLAY
## Combinations a sequence may form (from [CombatSettings]).
var allowed: Array[Combination] = ALL_COMBINATIONS.duplicate()


func _init(replay_timing: CombatSettings.Timing = CombatSettings.Timing.PLAYER_ADDS_REPLAY, allowed_combinations: Array[Combination] = ALL_COMBINATIONS) -> void:
	timing = replay_timing
	allowed = allowed_combinations.duplicate()


## Builds a tracker configured by [param settings].
static func from_settings(settings: CombatSettings) -> SequenceTracker:
	return SequenceTracker.new(settings.timing, settings.allowed_combinations())


## The allowed combinations that the player entries of [param list] satisfy, in [constant ALL_COMBINATIONS]
## order. Enemy entries are skipped. Zero or one player entry matches every allowed combination.
static func matching(list: Array[SequenceEntry], allowed_combinations: Array[Combination]) -> Array[Combination]:
	var players: Array[SequenceEntry] = []
	for entry: SequenceEntry in list:
		if not entry.is_enemy():
			players.append(entry)
	var out: Array[Combination] = []
	for combination: Combination in ALL_COMBINATIONS:
		if allowed_combinations.has(combination) and _fits(combination, players):
			out.append(combination)
	return out


static func _fits(combination: Combination, players: Array[SequenceEntry]) -> bool:
	for i: int in range(1, players.size()):
		var prev: SequenceEntry = players[i - 1]
		var cur: SequenceEntry = players[i]
		var ok: bool
		match combination:
			Combination.ASCENDING:
				ok = cur.cost > prev.cost
			Combination.DESCENDING:
				ok = cur.cost < prev.cost
			Combination.SAME_COST:
				ok = cur.cost == prev.cost
			Combination.SAME_KIND:
				ok = cur.kind() == prev.kind()
		if not ok:
			return false
	return true


## Short player-facing name of a combination.
static func combination_name(combination: Combination) -> String:
	match combination:
		Combination.ASCENDING:
			return "Ascending"
		Combination.DESCENDING:
			return "Descending"
		Combination.SAME_COST:
			return "Same cost"
		Combination.SAME_KIND:
			return "Same colour"
	return "?"


static func combination_names(list: Array[Combination]) -> String:
	var parts: PackedStringArray = []
	for combination: Combination in list:
		parts.append(combination_name(combination))
	return ", ".join(parts)


## Cost of the last player entry, or -1 when there is none (any card then fits).
func last_player_cost() -> int:
	for i: int in range(entries.size() - 1, -1, -1):
		if not entries[i].is_enemy():
			return entries[i].cost
	return -1


func has_player_entries() -> bool:
	return last_player_cost() >= 0


## Combinations the current sequence still matches (every allowed one while it has at most one player card).
func active_combinations() -> Array[Combination]:
	return matching(entries, allowed)


## Combinations the sequence would match with [param card] added (empty = the card breaks it).
func combinations_with(card: CardData) -> Array[Combination]:
	var list: Array[SequenceEntry] = entries.duplicate()
	list.append(SequenceEntry.of_card(card, null))
	return matching(list, allowed)


## Whether [param card] extends the sequence. A sequence without player entries accepts any card.
func would_extend(card: CardData) -> bool:
	return not has_player_entries() or not combinations_with(card).is_empty()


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
