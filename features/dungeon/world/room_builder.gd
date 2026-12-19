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
	var recipe: RoomRecipe = node.recipe if node != null else null
	if recipe == null or recipe.library == null:
		return null
	var last_problems: Array[String] = []
	var tries: int = 1 if seed_override >= 0 else recipe.max_attempts
	for attempt: int in tries:
		var seed_value: int = seed_override if seed_override >= 0 else RoomSeed.for_node(run_seed, node.id, attempt)
		var plan: RoomPlan = RoomGenerator.generate(seed_value, node.level, doors, node.is_perk(), recipe)
		if plan == null:
			last_problems = ["no layout fits"]
			continue
		last_problems = RoomPlanCheck.validate(plan, recipe)
		if not last_problems.is_empty():
			continue
		var built := Built.new()
		built.plan = plan
		built.layout = RoomAssembler.assemble(plan)
		built.seed_value = seed_value
		built.attempts = attempt + 1
		return built
	push_warning("RoomBuilder: node '%s' has no stitched room after %d attempts (run seed %d; last: %s): playing its hand-made room"
			% [node.id, tries, run_seed, "; ".join(last_problems)])
	return null
