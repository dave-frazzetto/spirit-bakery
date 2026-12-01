class_name YieldCalculator
extends RefCounted
## Pastries per recipe for a finished shift (Night Shift SDD 6, 14.4).
## Per batch: base = base_yield; bonus = 0 on MISS, otherwise
## max(1, roundi(base_yield * bonus fraction)). Batches of the same recipe are
## merged into one line, in first-appearance order.


static func calculate(plan: ShiftPlan, grade: ShiftResult.Grade, balance: RhythmBalance) -> Array[YieldLine]:
	var lines: Array[YieldLine] = []
	if plan == null:
		return lines
	var by_recipe: Dictionary[RecipeData, YieldLine] = {}
	var pct: float = ShiftGrading.bonus_for(grade, balance)
	for recipe: RecipeData in plan.batches:
		if recipe == null:
			continue
		var line: YieldLine = by_recipe.get(recipe, null)
		if line == null:
			line = YieldLine.new(recipe)
			by_recipe[recipe] = line
			lines.append(line)
		line.batches += 1
		line.base += recipe.base_yield
		line.bonus += batch_bonus(recipe.base_yield, grade, pct)
	return lines


## Bonus pastries for one batch of [param base_yield] at [param pct].
static func batch_bonus(base_yield: int, grade: ShiftResult.Grade, pct: float) -> int:
	if grade == ShiftResult.Grade.MISS:
		return 0
	return maxi(1, roundi(base_yield * pct))
