class_name RoomPlanCheck
extends RefCounted
## Proves a [RoomPlan] is playable before any node is built (node-free, so it runs at every room load): no sections on
## top of each other, one guarded door per link, every door on the far wall facing the camera, the feature deep and behind a branch, the boss section in the final room
## and in no other, the fight count, everything the
## witch needs reachable from the spawn on a [WalkGrid], a gathering spot at the spawn, nothing important in the first
## view, and open floor around every enemy for the fight staging. The tests add the real camera frustum
## ([RoomLayoutCheck]) on top.


## A gathering spot stands at most this far from the spawn, in metres.
const SPAWN_SPOT_RADIUS := 6.0


## The problems of [param plan]; empty when it is fine.
static func validate(plan: RoomPlan, recipe: RoomRecipe) -> Array[String]:
	if recipe == null or recipe.settings == null:
		return ["the recipe has no generation settings"] as Array[String]
	var problems: Array[String] = []
	_check_overlaps(plan, problems)
	_check_counts(plan, recipe, problems)
	if not problems.is_empty():
		return problems
	var walls: Array[Rect2] = plan.world_walls()
	walls.append_array(plan.find_boxes())
	var grid := WalkGrid.new(plan.world_floors(), walls)
	if not grid.flood(plan.spawn):
		problems.append("the spawn is not on walkable ground")
		return problems
	problems.append_array(reach_problems(plan, grid))
	_check_view(plan, recipe, problems)
	problems.append_array(WayHome.problems(plan.spawn, plan.world_floors(), plan.world_walls(), _things(plan),
			plan.find.covers() if plan.find != null else ([] as Array[Rect2])))
	_check_clearance(plan, recipe, grid, problems)
	return problems


## The middles of everything the witch uses or fights in [param plan].
static func _things(plan: RoomPlan) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for i: int in plan.placed.size():
		var p: RoomPlan.Placed = plan.placed[i]
		for door: SectionInfo.Door in p.info.doors:
			out.append_array([p.world(door.pos), p.world(door.guard_pos)])
		for k: int in p.info.optionals.size():
			if plan.optional_picks.has(Vector2i(i, k)):
				out.append(p.world(p.info.optionals[k].pos))
		for k: int in p.info.spots.size():
			if plan.kept_spots.has(Vector2i(i, k)):
				out.append(p.world(p.info.spots[k].pos))
		if p.info.has_feature:
			out.append(p.world(p.info.feature))
		if p.info.minibosses > 0:
			out.append(p.world(p.info.miniboss))
	return out


static func _check_overlaps(plan: RoomPlan, problems: Array[String]) -> void:
	var floors: Array[Rect2] = plan.world_floors()
	for a: int in floors.size():
		for b: int in range(a + 1, floors.size()):
			if floors[a].intersects(floors[b]):
				problems.append("two sections overlap at %s" % floors[a].get_center())
				return


static func _check_counts(plan: RoomPlan, recipe: RoomRecipe, problems: Array[String]) -> void:
	var doors: int = 0
	for p: RoomPlan.Placed in plan.placed:
		for door: SectionInfo.Door in p.info.doors:
			doors += 1
			if not door.has_guard:
				problems.append("a door has no guard")
			if not door.faces_camera():
				problems.append("a door does not face the camera")
			elif _has_floor_behind(plan, p.world(door.pos)):
				problems.append("a door is not on the far wall: there is floor behind it")
	if doors != plan.door_count:
		problems.append("%d exit doors, the node has %d links" % [doors, plan.door_count])
	if plan.guard_encounters.size() != doors:
		problems.append("not every guard has an encounter")
	for door: Vector2i in plan.guard_encounters:
		if plan.guard_encounters[door] == null:
			problems.append("a guard has no encounter (the ramp has none for level %d)" % plan.level)
			break
	for slot: Vector2i in plan.optional_picks:
		if plan.optional_picks[slot] == null:
			problems.append("an optional enemy has no encounter (the ramp has none for level %d)" % plan.level)
			break
	_check_boss(plan, recipe, problems)
	_check_den(plan, recipe, problems)
	var fights: int = (1 if doors > 0 or plan.final else 0) + plan.optional_picks.size()
	if (plan.door_count > 0 or plan.final) and fights != plan.fights:
		problems.append("%d fights, the recipe wants %d" % [fights, plan.fights])
	if plan.perk:
		if plan.feature_index < 0:
			problems.append("a perk room needs its feature chamber")
		else:
			var way: Array[int] = plan.way_to(plan.feature_index)
			if way.size() - 1 < recipe.settings.feature_min_depth:
				problems.append("the feature is only %d sections deep, want %d" % [way.size() - 1, recipe.settings.feature_min_depth])
			var branch: bool = false
			for index: int in way:
				if plan.placed[index].info.sockets.size() >= 3 and index != plan.feature_index:
					branch = true
			if not branch:
				problems.append("no branch on the way to the feature")
			if plan.placed[plan.feature_index].info.is_shop() != (plan.kind == MapNodeData.Kind.SHOP):
				problems.append("a shop room (and only it) has one of the shopkeeper's chambers")
	elif plan.feature_index >= 0:
		problems.append("a room without a feature has a feature chamber")


## True when another section's floor lies behind the 3 m opening of the door at [param door].
static func _has_floor_behind(plan: RoomPlan, door: Vector2) -> bool:
	var behind := Rect2(door + Vector2(-1.5, -1.0), Vector2(3.0, 0.5))
	return plan.world_floors().any(func(floor_rect: Rect2) -> bool: return floor_rect.intersects(behind))


## The final room holds exactly one boss section, deep in, with its own boss fight and a well; no other room holds one.
static func _check_boss(plan: RoomPlan, recipe: RoomRecipe, problems: Array[String]) -> void:
	var halls: int = 0
	for p: RoomPlan.Placed in plan.placed:
		if p.info.has_role("boss"):
			halls += 1
	if not plan.final:
		if halls > 0 or plan.boss_index >= 0:
			problems.append("only the final room holds the boss section")
		return
	if halls != 1 or plan.boss_index < 0:
		problems.append("the final room holds exactly one boss section (has %d)" % halls)
		return
	if plan.boss_encounter == null:
		problems.append("the boss section has no boss fight")
	var depth: int = plan.way_to(plan.boss_index).size() - 1
	if depth < recipe.settings.boss_min_depth:
		problems.append("the boss section is only %d sections deep, want %d" % [depth, recipe.settings.boss_min_depth])
	var stage: RoomStage = recipe.stage_for(plan.kind, plan.level, true)
	if stage != null and stage.well_chance >= 1.0 and plan.well.x < 0:
		problems.append("the final room always has a well (its table says so) and this layout has none")


## A miniboss room holds exactly one den, deep in, with its hard fight; no other room holds one.
static func _check_den(plan: RoomPlan, recipe: RoomRecipe, problems: Array[String]) -> void:
	var dens: int = 0
	for p: RoomPlan.Placed in plan.placed:
		if p.info.has_role("miniboss"):
			dens += 1
	if not plan.den:
		if dens > 0 or plan.miniboss_index >= 0:
			problems.append("only a miniboss room holds a den section")
		return
	if dens != 1 or plan.miniboss_index < 0:
		problems.append("a miniboss room holds exactly one den section (has %d)" % dens)
		return
	if plan.miniboss_encounter == null:
		problems.append("the den has no miniboss fight (the ramp has none for level %d)" % plan.level)
	var depth: int = plan.way_to(plan.miniboss_index).size() - 1
	if depth < recipe.settings.miniboss_min_depth:
		problems.append("the den is only %d sections deep, want %d" % [depth, recipe.settings.miniboss_min_depth])


## What the witch needs and cannot reach on [param grid], which was flooded from the spawn.
static func reach_problems(plan: RoomPlan, grid: WalkGrid) -> Array[String]:
	var problems: Array[String] = []
	var near_spawn: bool = false
	for i: int in plan.placed.size():
		var p: RoomPlan.Placed = plan.placed[i]
		for door: SectionInfo.Door in p.info.doors:
			if not grid.reached(p.world(door.front), 1.0):
				problems.append("a door at %s cannot be reached from the spawn" % p.world(door.pos))
		if p.info.has_feature and not grid.reached(p.world(p.info.feature), 2.0):
			problems.append("the feature at %s cannot be reached from the spawn" % p.world(p.info.feature))
		if p.info.bosses > 0 and not grid.reached(p.world(p.info.boss), 3.0):
			problems.append("the boss at %s cannot be reached from the spawn" % p.world(p.info.boss))
		if p.info.minibosses > 0 and not grid.reached(p.world(p.info.miniboss), 3.0):
			problems.append("the miniboss at %s cannot be reached from the spawn" % p.world(p.info.miniboss))
		if p.info.pentagrams > 0 and not grid.reached(p.world(p.info.pentagram), 1.5):
			problems.append("the pentagram at %s cannot be reached from the spawn" % p.world(p.info.pentagram))
		for k: int in p.info.spots.size():
			if plan.kept_spots.has(Vector2i(i, k)):
				var spot: Vector2 = p.world(p.info.spots[k].pos)
				if not grid.reached(spot, 1.6):
					problems.append("a gathering spot at %s cannot be reached from the spawn" % spot)
				if spot.distance_to(plan.spawn) <= SPAWN_SPOT_RADIUS:
					near_spawn = true
		for k: int in p.info.optionals.size():
			if plan.optional_picks.has(Vector2i(i, k)):
				var at: Vector2 = p.world(p.info.optionals[k].pos)
				if not grid.reached(at, 3.0):
					problems.append("an optional enemy at %s cannot be reached from the spawn" % at)
	if not near_spawn:
		problems.append("no gathering spot within %.0f m of the spawn" % SPAWN_SPOT_RADIUS)
	return problems


static func _check_view(plan: RoomPlan, recipe: RoomRecipe, problems: Array[String]) -> void:
	var half: Vector2 = recipe.settings.spawn_view_half
	var view := Rect2(plan.spawn + recipe.settings.spawn_view_offset - half, half * 2.0)
	for p: RoomPlan.Placed in plan.placed:
		for door: SectionInfo.Door in p.info.doors:
			if view.has_point(p.world(door.pos)) or view.has_point(p.world(door.guard_pos)):
				problems.append("a door or guard at %s is in the first view" % p.world(door.pos))
		if p.info.has_feature and view.has_point(p.world(p.info.feature)):
			problems.append("the feature is in the first view")
		if p.info.minibosses > 0 and view.has_point(p.world(p.info.miniboss)):
			problems.append("the miniboss is in the first view")
		if (p.info.bosses > 0 and view.has_point(p.world(p.info.boss))) or (p.info.pentagrams > 0 and view.has_point(p.world(p.info.pentagram))):
			problems.append("the boss or the pentagram is in the first view")


static func _check_clearance(plan: RoomPlan, recipe: RoomRecipe, grid: WalkGrid, problems: Array[String]) -> void:
	for i: int in plan.placed.size():
		var p: RoomPlan.Placed = plan.placed[i]
		var spots: Array[Vector2] = []
		for door: SectionInfo.Door in p.info.doors:
			spots.append(p.world(door.guard_pos))
		for k: int in p.info.optionals.size():
			if plan.optional_picks.has(Vector2i(i, k)):
				spots.append(p.world(p.info.optionals[k].pos))
		if p.info.bosses > 0:
			spots.append(p.world(p.info.boss))
		if p.info.minibosses > 0:
			spots.append(p.world(p.info.miniboss))
		for at: Vector2 in spots:
			if grid.open_ratio(at, recipe.settings.clearance_radius) < recipe.settings.clearance_ratio:
				problems.append("not enough open floor around the enemy at %s for a fight" % at)
