class_name NightShift
extends RefCounted
## Applies a finished night shift to GameState (Night Shift SDD 11.8b, 14.4,
## 16.4): computes the yield lines, consumes the plan's ingredients once, adds
## the pastries, spoils every remaining ingredient into the compost bin, locks
## the next shift until a dungeon run ends and clears the pending plan.
## Applying the same result twice does nothing the second time.


static func apply(result: ShiftResult, balance: RhythmBalance) -> void:
	if result == null or result.applied:
		return
	result.applied = true
	result.lines = YieldCalculator.calculate(result.plan, result.grade, balance)
	var reserved: Dictionary[StringName, int] = result.plan.reserved_ingredients()
	if not GameState.remove_ingredients(reserved):
		# Should not happen (the plan was checked); consume what is there.
		for id: StringName in reserved:
			GameState.remove_ingredient(id, mini(reserved[id], GameState.get_ingredient_count(id)))
	for line: YieldLine in result.lines:
		if line.total() > 0:
			GameState.add_crafted_good(line.recipe.id, line.total())
	result.spoiled = GameState.spoil_all_ingredients()
	GameState.shift_locked = true
	GameState.pending_shift = null
