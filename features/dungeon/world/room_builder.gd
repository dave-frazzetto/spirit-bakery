class_name RoomBuilder
extends RefCounted
## Builds the room of a map node that has a recipe: tries the node's seeds in turn (the seed of the run and the node,
## then derived ones) until a layout passes [RoomPlanCheck]. Returns null only when every attempt failed: the host then
## plays the node's hand-made room and the warning names the seed.

## What a build produced: the layout, the seed that worked and how many attempts it took (1 = the first seed).
class Built:
	extends RefCounted
	var layout: RoomLayout
	var plan: RoomPlan
	var seed_value: int = 0
	var attempts: int = 0


## [param run_seed]: the run's rng seed. [param seed_override] >= 0 builds from that exact seed (the debug menu).
## [param doors]: the node's links.
static func build(node: MapNodeData, doors: int, run_seed: int, seed_override: int = -1) -> Built:
	var planned: RoomPlanner.Planned = RoomPlanner.plan(node, doors, run_seed, seed_override)
	if planned == null:
		return null
	var built := Built.new()
	built.plan = planned.plan
	built.layout = RoomAssembler.assemble(planned.plan)
	built.seed_value = planned.seed_value
	built.attempts = planned.attempts
	var short: int = planned.plan.gather_shortfall()
	if short > 0:
		push_warning("RoomBuilder: the room of '%s' (seed %d) has places for %d of its %d ingredients"
				% [node.id, planned.seed_value, planned.plan.gather_total - short, planned.plan.gather_total])
	return built
