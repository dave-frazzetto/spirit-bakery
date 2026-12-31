class_name RoomPlanner
extends RefCounted
## Finds the plan of a node's stitched room: derived seeds (see [RoomSeed]) are tried in turn until a plan passes
## [RoomPlanCheck]. Node-free: [RoomBuilder] assembles the result into nodes, the route sim reads its fights.


class Planned:
	extends RefCounted
	var plan: RoomPlan
	var seed_value: int = 0
	## Attempts it took (1 = the node's first seed passed).
	var attempts: int = 0


## [param run_seed]: the run's rng seed. [param seed_override] >= 0 plans from that exact seed (the debug menu).
## [param doors]: the node's links. Null when the node has no recipe or no attempt passed.
static func plan(node: MapNodeData, doors: int, run_seed: int, seed_override: int = -1) -> Planned:
	var recipe: RoomRecipe = node.recipe if node != null else null
	if recipe == null or recipe.library == null or recipe.settings == null:
		return null
	var last_problems: Array[String] = []
	var tries: int = 1 if seed_override >= 0 else recipe.settings.max_attempts
	for attempt: int in tries:
		var seed_value: int = seed_override if seed_override >= 0 else RoomSeed.for_node(run_seed, node.id, attempt)
		var found: RoomPlan = RoomGenerator.generate(seed_value, node.level, doors, node.is_perk(), recipe, int(node.kind), node.is_final)
		if found == null:
			last_problems = ["no layout fits"]
			continue
		last_problems = RoomPlanCheck.validate(found, recipe)
		if not last_problems.is_empty():
			continue
		# After the check: a find or a solid prop that does not fit is left out, never the seed.
		found.biome = DungeonBiomes.kind_for_node(node)
		found.find = FindPicker.pick(found, FindLibrary.load_default(), recipe)
		found.cosmetics = SolidPropCheck.prune(found, CosmeticPicker.pick(found, recipe.props), recipe.props)
		var planned := Planned.new()
		planned.plan = found
		planned.seed_value = seed_value
		planned.attempts = attempt + 1
		return planned
	push_warning("RoomPlanner: node '%s' has no stitched room after %d attempts (run seed %d; last: %s)"
			% [node.id, tries, run_seed, "; ".join(last_problems)])
	return null
