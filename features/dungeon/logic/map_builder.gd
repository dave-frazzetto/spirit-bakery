class_name MapBuilder
extends RefCounted
## The map of a run: tries the run's map seeds in turn (a map that fails [MapCheck] derives the next seed) and returns the
## first that passes. Node-free; a run keeps one map because the seed comes from the run's seed (ADR
## `dungeon-maps-are-generated-from-the-run-seed`), and a saved run rebuilds it the same way.

class Built extends RefCounted:
	var map: DungeonMapData
	var seed_value: int = 0
	## Seeds tried, the one that passed included (1 = the first).
	var attempts: int = 0


## [param run_seed]: the run's rng seed. [param seed_override] >= 0 builds from that exact map seed (debug, tests); one try.
## Null when no seed passed (the host ends the run with an error).
static func build(settings: MapGenerationSettings, run_seed: int, seed_override: int = -1) -> Built:
	if settings == null:
		return null
	var tries: int = 1 if seed_override >= 0 else settings.max_attempts
	var last: PackedStringArray = []
	for attempt: int in tries:
		var seed_value: int = seed_override if seed_override >= 0 else RoomSeed.for_map(run_seed, attempt)
		var map: DungeonMapData = MapGenerator.generate(seed_value, settings)
		if map == null:
			last = PackedStringArray(["no graph fits"])
			continue
		last = MapCheck.validate(map, settings)
		if not last.is_empty():
			continue
		var built := Built.new()
		built.map = map
		built.seed_value = seed_value
		built.attempts = attempt + 1
		return built
	push_warning("MapBuilder: no map after %d attempts (run seed %d; last: %s)" % [tries, run_seed, "; ".join(last)])
	return null
