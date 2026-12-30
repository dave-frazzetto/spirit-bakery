class_name HiddenIngredientPlan
extends RefCounted
## Node-free rule of the one ingredient that may lie hidden in a room's tall grass (ADR
## tall-grass-grows-in-patches-in-the-sunken-forest-and-hides-only-the-witch): whether, which ([IngredientDrops], by the
## room's depth) and where. The patches are the same in every run, so all of it is rolled from the run's own seed. Points
## and rects are on the ground in world x, z. The numbers are in [IngredientDropSettings].

## Places tried in each patch before the next one.
const TRIES := 40
const CELL := 0.5


class Hidden:
	extends RefCounted
	var at: Vector2
	var ingredient: IngredientData


## The hidden ingredient of a room of map level [param level], or null: most often because the roll says so, else because no patch
## has a place that can be walked to and lies off the ways from [param spawn] to the [param doors]. [param solids] are the
## boxes nobody can walk through.
static func roll(settings: IngredientDropSettings, level: int, seed_value: int, patches: Array[TallGrassPlan.Patch],
		floors: Array[Rect2], solids: Array[Rect2], spawn: Vector2, doors: Array[Vector2]) -> Hidden:
	if settings == null or patches.is_empty() or floors.is_empty():
		return null
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	if rng.randf() >= settings.grass_share:
		return null
	var hidden := Hidden.new()
	hidden.ingredient = IngredientDrops.pick(settings, level, rng)
	if hidden.ingredient == null:
		return null
	var grid: AStarGrid2D = _grid(floors, solids)
	var start: Vector2i = _cell(grid, spawn)
	var ways := PackedVector2Array([spawn])
	for door: Vector2 in doors:
		# A door may stand inside a wall's margin: the way to the nearest place before it.
		ways.append_array(grid.get_point_path(start, _cell(grid, door), true))
	var left: Array[TallGrassPlan.Patch] = patches.duplicate()
	while not left.is_empty():
		var patch: TallGrassPlan.Patch = left.pop_at(rng.randi_range(0, left.size() - 1))
		for i: int in TRIES:
			# The square root spreads the places evenly over the oval.
			var out: float = sqrt(rng.randf()) * settings.grass_inside
			hidden.at = patch.center + Vector2.from_angle(rng.randf() * TAU) * out * patch.radii
			if _off(ways, hidden.at, settings.grass_off_way) and _reachable(grid, start, hidden.at):
				return hidden
	return null


static func _off(ways: PackedVector2Array, at: Vector2, metres: float) -> bool:
	for point: Vector2 in ways:
		if point.distance_to(at) < metres:
			return false
	return true


static func _reachable(grid: AStarGrid2D, start: Vector2i, at: Vector2) -> bool:
	var cell: Vector2i = _cell(grid, at)
	return not grid.is_point_solid(cell) and not grid.get_id_path(start, cell).is_empty()


## Where the witch can walk: the floors without the solids, grown by the room she needs.
static func _grid(floors: Array[Rect2], solids: Array[Rect2]) -> AStarGrid2D:
	var bounds: Rect2 = floors[0]
	for rect: Rect2 in floors:
		bounds = bounds.merge(rect)
	var grid := AStarGrid2D.new()
	grid.cell_size = Vector2.ONE * CELL
	grid.offset = bounds.position + grid.cell_size * 0.5
	grid.region = Rect2i(Vector2i.ZERO, Vector2i((bounds.size / CELL).ceil()).max(Vector2i.ONE))
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	grid.fill_solid_region(grid.region, true)
	for rect: Rect2 in floors:
		grid.fill_solid_region(_cells(grid, rect), false)
	for rect: Rect2 in solids:
		grid.fill_solid_region(_cells(grid, rect.grow(WalkGrid.AGENT_RADIUS)), true)
	return grid


## The cells whose middle lies in [param rect].
static func _cells(grid: AStarGrid2D, rect: Rect2) -> Rect2i:
	var low := Vector2i(((rect.position - grid.offset) / CELL).ceil())
	var high := Vector2i(((rect.end - grid.offset) / CELL).floor())
	return Rect2i(low, (high - low + Vector2i.ONE).max(Vector2i.ZERO)).intersection(grid.region)


## The cell of [param point], or the nearest one of the grid.
static func _cell(grid: AStarGrid2D, point: Vector2) -> Vector2i:
	return Vector2i(((point - grid.offset) / CELL).round()).clamp(Vector2i.ZERO, grid.region.size - Vector2i.ONE)
