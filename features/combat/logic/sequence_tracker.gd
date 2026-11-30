class_name SequenceTracker
extends RefCounted
## The ordered sequence of entries (SDD 7.3, 7.4, 11.1). Pure list logic.
##
## - A PLAYER card extends when it LINKS to the previous player entry by at least one allowed combination
##   (PRD sequence-combinations): cost a step up, same cost or same colour (card kind); a step down is a
##   fourth combination that [CombatSettings] leaves switched off.
##   Each card is judged only against the one before it, so combinations mix freely along a sequence.
##   Enemy entries have no cost or colour and are ignored.
## - A card that does not fit BREAKS the sequence: every entry (enemy ones too) is cleared and the card
##   starts a new one.
## - Enemy entries vanish when their owner dies.
## - [member timing] is the single setting that decides when the sequence replays.

enum Combination {
	ASCENDING, ## Costs more than the previous player card, by at most [member cost_step].
	DESCENDING, ## Costs less than the previous player card, by at most [member cost_step].
	SAME_COST, ## Costs the same as the previous player card.
	SAME_KIND, ## Has the colour ([member CardData.kind]) of the previous player card.
}

const ALL_COMBINATIONS: Array[Combination] = [
	Combination.ASCENDING, Combination.DESCENDING, Combination.SAME_COST, Combination.SAME_KIND,
]

var entries: Array[SequenceEntry] = []
var timing: CombatSettings.Timing = CombatSettings.Timing.PLAYER_ADDS_REPLAY
## Combinations a sequence may form (from [CombatSettings]).
var allowed: Array[Combination] = ALL_COMBINATIONS.duplicate()
## Largest cost difference that still counts as ascending or descending (from [CombatSettings]).
var cost_step: int = 1


func _init(replay_timing: CombatSettings.Timing = CombatSettings.Timing.PLAYER_ADDS_REPLAY, allowed_combinations: Array[Combination] = ALL_COMBINATIONS, max_cost_step: int = 1) -> void:
	timing = replay_timing
	allowed = allowed_combinations.duplicate()
	cost_step = max_cost_step


## Builds a tracker configured by [param settings].
static func from_settings(settings: CombatSettings) -> SequenceTracker:
	return SequenceTracker.new(settings.timing, settings.allowed_combinations(), settings.max_cost_step)


## The allowed combinations by which a card of [param cost] and [param kind] follows [param previous]
## (a player entry), in [constant ALL_COMBINATIONS] order. Empty = it does not fit.
func links(previous: SequenceEntry, cost: int, kind: CardData.Kind) -> Array[Combination]:
	var out: Array[Combination] = []
	for combination: Combination in ALL_COMBINATIONS:
		if not allowed.has(combination):
			continue
		var linked: bool = kind == previous.kind() if combination == Combination.SAME_KIND else _cost_links(combination, cost - previous.cost)
		if linked:
			out.append(combination)
	return out


## Whether a cost difference of [param diff] (new minus previous) satisfies a cost combination.
func _cost_links(combination: Combination, diff: int) -> bool:
	match combination:
		Combination.ASCENDING:
			return diff > 0 and diff <= cost_step
		Combination.DESCENDING:
			return diff < 0 and -diff <= cost_step
		Combination.SAME_COST:
			return diff == 0
	return false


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


## The player entry the next card is judged against, or null (enemy entries are skipped).
static func last_player_in(list: Array[SequenceEntry]) -> SequenceEntry:
	for i: int in range(list.size() - 1, -1, -1):
		if not list[i].is_enemy():
			return list[i]
	return null


## Cost of the last player entry, or -1 when there is none (any card then fits).
func last_player_cost() -> int:
	var last: SequenceEntry = last_player_in(entries)
	return last.cost if last != null else -1


func has_player_entries() -> bool:
	return last_player_in(entries) != null


## Combinations linking [param card] to the last player entry. Empty when it would break the sequence, and
## also when there is no player entry to link to (use [method would_extend] for the verdict).
func combinations_with(card: CardData) -> Array[Combination]:
	var last: SequenceEntry = last_player_in(entries)
	if last == null:
		return []
	return links(last, card.cost, card.kind)


## Whether [param card] extends the sequence. A sequence without player entries accepts any card.
func would_extend(card: CardData) -> bool:
	return not has_player_entries() or not combinations_with(card).is_empty()


## The card costs (within [param min_cost]..[param max_cost]) that would follow [param previous] by cost alone.
func linking_costs(previous: SequenceEntry, min_cost: int = 0, max_cost: int = 5) -> Array[int]:
	var out: Array[int] = []
	for cost: int in range(min_cost, max_cost + 1):
		for combination: Combination in allowed:
			if _cost_links(combination, cost - previous.cost):
				out.append(cost)
				break
	return out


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
