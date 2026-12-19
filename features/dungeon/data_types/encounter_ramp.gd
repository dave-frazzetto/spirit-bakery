class_name EncounterRamp
extends Resource
## Which encounters a generated room may use at which map level (`data/dungeon/encounter_ramp.tres`). Replaces the
## per-node `guard_encounters` / `optional_encounters` arrays of a hand-made room.

@export var entries: Array[EncounterRampEntry] = []


## An encounter for [param level]: a guard or an optional enemy, never one of [param used] (an encounter appears once
## per room) unless nothing else fits. The window widens by one level either way when nothing fits exactly.
func pick(level: int, as_guard: bool, rng: RandomNumberGenerator, used: Array[EncounterData]) -> EncounterData:
	for widen: int in 3:
		var pool: Array[EncounterRampEntry] = _fitting(level, as_guard, widen, used)
		if not pool.is_empty():
			return _weighted(pool, rng).encounter
	# Everything fitting is taken: allow a repeat rather than fail.
	var any: Array[EncounterRampEntry] = _fitting(level, as_guard, 2, [] as Array[EncounterData])
	if any.is_empty():
		return null
	return _weighted(any, rng).encounter


func _fitting(level: int, as_guard: bool, widen: int, used: Array[EncounterData]) -> Array[EncounterRampEntry]:
	var pool: Array[EncounterRampEntry] = []
	for entry: EncounterRampEntry in entries:
		if entry == null or entry.encounter == null or used.has(entry.encounter):
			continue
		if (as_guard and not entry.as_guard) or (not as_guard and not entry.as_optional):
			continue
		if level < entry.min_level - widen or level > entry.max_level + widen:
			continue
		pool.append(entry)
	return pool


static func _weighted(pool: Array[EncounterRampEntry], rng: RandomNumberGenerator) -> EncounterRampEntry:
	var total: float = 0.0
	for entry: EncounterRampEntry in pool:
		total += maxf(entry.weight, 0.0)
	if total <= 0.0:
		return pool[rng.randi_range(0, pool.size() - 1)]
	var roll: float = rng.randf() * total
	for entry: EncounterRampEntry in pool:
		roll -= maxf(entry.weight, 0.0)
		if roll <= 0.0:
			return entry
	return pool[pool.size() - 1]
