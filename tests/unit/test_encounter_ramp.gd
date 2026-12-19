extends GutTest
## The encounter ramp of stitched rooms: the encounters that fit a level, no repeats, a window that widens.


func _entry(level_min: int, level_max: int, guard: bool = true, optional: bool = true) -> EncounterRampEntry:
	var entry := EncounterRampEntry.new()
	entry.encounter = EncounterData.new()
	entry.min_level = level_min
	entry.max_level = level_max
	entry.as_guard = guard
	entry.as_optional = optional
	return entry


func test_only_encounters_that_fit_the_level_and_role_are_picked() -> void:
	var ramp := EncounterRamp.new()
	var early: EncounterRampEntry = _entry(2, 3)
	var late: EncounterRampEntry = _entry(6, 7)
	var guard_only: EncounterRampEntry = _entry(4, 5, true, false)
	ramp.entries = [early, late, guard_only] as Array[EncounterRampEntry]
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for i: int in 20:
		assert_eq(ramp.pick(2, true, rng, [] as Array[EncounterData]), early.encounter, "level 2 picks the early one")
	assert_eq(ramp.pick(4, true, rng, [] as Array[EncounterData]), guard_only.encounter, "a guard-only entry serves a guard")
	var optional_at_4: EncounterData = ramp.pick(4, false, rng, [] as Array[EncounterData])
	assert_ne(optional_at_4, guard_only.encounter, "but never an optional enemy")


func test_used_encounters_are_skipped_and_the_window_widens() -> void:
	var ramp := EncounterRamp.new()
	var a: EncounterRampEntry = _entry(3, 3)
	var b: EncounterRampEntry = _entry(4, 4)
	ramp.entries = [a, b] as Array[EncounterRampEntry]
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	assert_eq(ramp.pick(3, false, rng, [a.encounter] as Array[EncounterData]), b.encounter, "the used one is skipped, the next level is used")
	var repeat: EncounterData = ramp.pick(3, false, rng, [a.encounter, b.encounter] as Array[EncounterData])
	assert_true(repeat == a.encounter or repeat == b.encounter, "when all are used a repeat is allowed rather than no fight")
	assert_null(EncounterRamp.new().pick(3, false, rng, [] as Array[EncounterData]), "an empty ramp has nothing")
