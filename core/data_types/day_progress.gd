class_name DayProgress
extends Resource
## The assumed progress of a good player day by day (`data/balance/day_progress.tres`): the stars, Obols, popularity
## and upgrades owned at the start of each day. The route sim gives its witch the stars of day N (`day=N`) and the
## debug menu's "Jump to day" builds that morning, so playtests start where the balance numbers were measured
## (ADR dungeon-balance-targets-a-first-boss-win-around-day-6). An estimate, not a rule of the game.

## Familiar whose stars [member star_buy_order] names.
@export var familiar: StringName = &"obi"
## Stars in the order a player is assumed to buy them, one rank per star bought.
@export var star_buy_order: Array[StringName] = []
## Index 0 is day 1; past the end the last entry holds.
@export var days: Array[DayProgressEntry] = []


## The entry of [param day] (1-based, clamped); a default entry when [member days] is empty.
func entry_for(day: int) -> DayProgressEntry:
	if days.is_empty():
		return DayProgressEntry.new()
	return days[clampi(day - 1, 0, days.size() - 1)]


## The first [param count] stars of [member star_buy_order] as star id -> rank.
func loadout(count: int) -> Dictionary[StringName, int]:
	var ranks: Dictionary[StringName, int] = {}
	for i: int in mini(count, star_buy_order.size()):
		var id: StringName = star_buy_order[i]
		ranks[id] = ranks.get(id, 0) + 1
	return ranks


## The star ranks owned on [param day].
func loadout_for_day(day: int) -> Dictionary[StringName, int]:
	return loadout(entry_for(day).stars)
