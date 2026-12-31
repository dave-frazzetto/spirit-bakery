class_name FindPicker
extends RefCounted
## Decides whether a planned room holds a walk-in find ([FindData]), which one and round which gathering spot.
## Node-free and a pure function of the room's seed, with numbers of its own, so it changes nothing else of the plan and
## Continue rebuilds the same find. It runs on a plan that has already passed [RoomPlanCheck]: the plan is checked again
## with the find's boxes, the next spot is tried when that fails, and at last the find is left out. A find never costs a
## room its seed (a resumed room has one try).

## A wall at least this thick both ways is a giant column, and how far its drawing reaches past its block, in metres.
const COLUMN_SIDE := 1.0
const COLUMN_REACH := 0.3

class Pick:
	extends RefCounted
	var find: FindData
	## The gathering spot it stands round (section, spot index).
	var spot: Vector2i = Vector2i(-1, -1)
	## Where the scene's origin stands (world x, z).
	var at: Vector2 = Vector2.ZERO

	## The floor under its drawings and its collision boxes, in room coordinates.
	func covers() -> Array[Rect2]:
		return FindPicker.moved(find.covers(), at)

	func boxes() -> Array[Rect2]:
		return FindPicker.moved(find.boxes(), at)


## The find of [param plan], or null. Null in the final room, which is the boss's.
static func pick(plan: RoomPlan, library: FindLibrary, recipe: RoomRecipe) -> Pick:
	if library == null or plan.final:
		return null
	var rng := RandomNumberGenerator.new()
	rng.seed = RoomSeed.fnv1a("%d:finds" % plan.seed_value)
	var roll: float = rng.randf()
	var choice: float = rng.randf()
	if roll >= library.chance:
		return null
	var find: FindData = _choose(library, plan.biome, choice)
	if find == null:
		return null
	var spots: Array[Vector2i] = candidate_spots(plan)
	for i: int in range(spots.size() - 1, 0, -1):
		var other: int = rng.randi_range(0, i)
		var swapped: Vector2i = spots[i]
		spots[i] = spots[other]
		spots[other] = swapped
	return place(plan, find, spots, library, recipe)


## [param find] at the first of [param spots] (and of its places round it) where it fits, or null. The plan is left as it was.
static func place(plan: RoomPlan, find: FindData, spots: Array[Vector2i], library: FindLibrary, recipe: RoomRecipe) -> Pick:
	var floors: Array[Rect2] = plan.world_floors()
	var walls: Array[Rect2] = plan.world_walls()
	var before: Pick = plan.find
	var places: Array[Vector2] = find.places(library.search, library.search_step)
	for spot: Vector2i in spots:
		var p: RoomPlan.Placed = plan.placed[spot.x]
		for offset: Vector2 in places:
			var made := Pick.new()
			made.find = find
			made.spot = spot
			made.at = p.world(p.info.spots[spot.y].pos) + offset
			if not _is_clear(plan, made, floors, walls, library):
				continue
			plan.find = made
			var problems: Array[String] = RoomPlanCheck.validate(plan, recipe)
			plan.find = before
			if problems.is_empty():
				return made
	return null


## The kept gathering spots a find may stand round: never the well's, never one by the way in, never one in a
## shopkeeper's chamber (it would stand in the way round his columns).
static func candidate_spots(plan: RoomPlan) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i: int in range(1, plan.placed.size()):
		if plan.placed[i].info.is_shop():
			continue
		for k: int in plan.placed[i].info.spots.size():
			var key := Vector2i(i, k)
			if plan.kept_spots.has(key) and key != plan.well:
				out.append(key)
	return out


static func moved(rects: Array[Rect2], by: Vector2) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for rect: Rect2 in rects:
		out.append(Rect2(rect.position + by, rect.size))
	return out


## Metres from [param point] to the nearest of [param rects] (0 inside one).
static func distance_to(rects: Array[Rect2], point: Vector2) -> float:
	var nearest: float = INF
	for rect: Rect2 in rects:
		nearest = minf(nearest, point.distance_to(point.clamp(rect.position, rect.end)))
	return nearest


## One of the finds of [param biome] by weight; null when it has none, or when the weights leave room for none
## ([member FindData.weight]).
static func _choose(library: FindLibrary, biome: DungeonBiome.Kind, choice: float) -> FindData:
	var fitting: Array[FindData] = []
	var total: float = 0.0
	for find: FindData in library.finds:
		if find != null and find.fits_biome(biome) and find.weight > 0.0:
			fitting.append(find)
			total += find.weight
	var at: float = choice * maxf(total, 1.0)
	for find: FindData in fitting:
		at -= find.weight
		if at < 0.0:
			return find
	return null


static func _is_clear(plan: RoomPlan, made: Pick, floors: Array[Rect2], walls: Array[Rect2], library: FindLibrary) -> bool:
	var covers: Array[Rect2] = made.covers()
	var boxes: Array[Rect2] = made.boxes()
	for rect: Rect2 in covers + boxes:
		if not _on_floor(rect, floors) or walls.any(func(wall: Rect2) -> bool: return wall.intersects(rect)):
			return false
	if walls.any(func(wall: Rect2) -> bool: return _hides(wall, covers, library.clear_column)):
		return false
	if distance_to(covers, plan.spawn) < library.clear_spawn:
		return false
	for i: int in plan.placed.size():
		var p: RoomPlan.Placed = plan.placed[i]
		for door: SectionInfo.Door in p.info.doors:
			if distance_to(covers, p.world(door.pos)) < library.clear_door \
					or distance_to(covers, p.world(door.front)) < library.clear_door:
				return false
		var enemies: Array[Vector2] = []
		for door: SectionInfo.Door in p.info.doors:
			enemies.append(p.world(door.guard_pos))
		for k: int in p.info.optionals.size():
			if plan.optional_picks.has(Vector2i(i, k)):
				enemies.append(p.world(p.info.optionals[k].pos))
		if p.info.minibosses > 0:
			enemies.append(p.world(p.info.miniboss))
		for at: Vector2 in enemies:
			if distance_to(boxes, at) < library.clear_enemy_box or distance_to(covers, at) < library.clear_enemy:
				return false
		if p.info.has_feature and distance_to(covers, p.world(p.info.feature)) < library.clear_feature:
			return false
		for k: int in p.info.spots.size():
			var key := Vector2i(i, k)
			if not plan.kept_spots.has(key):
				continue
			var spot: Vector2 = p.world(p.info.spots[k].pos)
			if key == plan.well:
				if distance_to(covers, spot) < library.clear_well:
					return false
			elif key == made.spot:
				# Its own spot: nothing solid on it.
				if distance_to(boxes, spot) < library.clear_spot:
					return false
			elif distance_to(covers, spot) < library.clear_spot:
				return false
	return true


## True when [param wall] is a giant column (thick both ways) that stands before one of [param covers], within
## [param reach] metres towards the camera.
static func _hides(wall: Rect2, covers: Array[Rect2], reach: float) -> bool:
	if minf(wall.size.x, wall.size.y) < COLUMN_SIDE:
		return false
	return covers.any(func(cover: Rect2) -> bool:
		return wall.position.y >= cover.end.y - 0.01 and wall.position.y - cover.end.y < reach \
				and wall.position.x - COLUMN_REACH < cover.end.x and wall.end.x + COLUMN_REACH > cover.position.x)


## True when the whole of [param rect] is ground (the floors may touch or overlap).
static func _on_floor(rect: Rect2, floors: Array[Rect2]) -> bool:
	for x: float in [0.0, 0.5, 1.0]:
		for y: float in [0.0, 0.5, 1.0]:
			var point: Vector2 = rect.position + rect.size * Vector2(x, y)
			if not floors.any(func(f: Rect2) -> bool: return f.grow(0.01).has_point(point)):
				return false
	return true
