class_name WellRules
extends RefCounted
## The sacrificial well's rules (node-free, over a [RunState]): each well (id = its map node) can be fed once; the
## price is [member WellSettings.base_price] plus [member WellSettings.price_step] per well fed earlier in the run;
## feeding spends bones (Obi's EXP, [member RunState.bones_gained], is unchanged) and heals
## [code]RunState.heal_amount_for(max, heal_fraction)[/code], at least [member WellSettings.min_heal]. At full
## health the well refuses: nothing is spent and the well stays unfed.

enum Outcome {
	## Bones spent, the witch healed, the well is spent for good.
	FED,
	## Not enough bones: nothing happens.
	CANNOT_AFFORD,
	## Full health: the well takes no charity, nothing spent.
	FULL_HEALTH,
	## Already fed this run.
	SPENT,
}


## The bones the next feeding costs in [param run].
static func price(run: RunState, settings: WellSettings) -> int:
	return settings.base_price + settings.price_step * run.wells_fed.size()


## Health a feeding would restore (before the max-health cap).
static func heal_amount(run: RunState, settings: WellSettings) -> int:
	return maxi(RunState.heal_amount_for(run.max_health, settings.heal_fraction), settings.min_heal)


static func is_spent(run: RunState, well_id: StringName) -> bool:
	return run.wells_fed.has(well_id)


## What feeding [param well_id] would do now, without doing it.
static func check(run: RunState, well_id: StringName, settings: WellSettings) -> Outcome:
	if is_spent(run, well_id):
		return Outcome.SPENT
	if not run.can_afford(price(run, settings)):
		return Outcome.CANNOT_AFFORD
	if run.health >= run.max_health:
		return Outcome.FULL_HEALTH
	return Outcome.FED


## Feeds [param well_id]: on [constant Outcome.FED] pays the price, heals and marks the well spent. Returns
## {outcome: Outcome, paid: int, healed: int}.
static func feed(run: RunState, well_id: StringName, settings: WellSettings) -> Dictionary:
	var outcome: Outcome = check(run, well_id, settings)
	var result: Dictionary = {"outcome": outcome, "paid": 0, "healed": 0}
	if outcome != Outcome.FED:
		return result
	var cost: int = price(run, settings)
	run.spend_bones(cost)
	run.wells_fed.append(well_id)
	result["paid"] = cost
	result["healed"] = run.heal(heal_amount(run, settings))
	return result
