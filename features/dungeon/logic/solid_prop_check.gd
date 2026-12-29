class_name SolidPropCheck
extends RefCounted
## Leaves out the solid cosmetic props ([member CosmeticProp.foot]) that would be in the way of a planned room: a box too
## near a gate, an enemy, a gathering spot, the well, the feature, the spawn or the find, or one that closes or badly
## narrows a way. One that is only a little too near is moved aside first. Node-free and a pure function of the plan; it runs after [CosmeticPicker], so like a find
## ([FindPicker]) a prop never costs a room its seed. Walk-through props are never touched.

## Ground (in cells of [WalkGrid]) that solid props may cut off together in one place: one square metre, a bare corner
## behind a prop.
const POCKET_CELLS := 4
## How far a prop that is too near something may be moved aside before it is left out, in metres (the candles beside a
## gate would often touch its guard).
const NUDGES: Array[float] = [0.25, 0.5]


## [param picks] without the solid props that are in the way.
static func prune(plan: RoomPlan, picks: Dictionary[Vector2i, CosmeticPicker.Pick], library: CosmeticPropLibrary) \
		-> Dictionary[Vector2i, CosmeticPicker.Pick]:
	var out: Dictionary[Vector2i, CosmeticPicker.Pick] = picks.duplicate()
	var boxes: Dictionary[Vector2i, Rect2] = {}
	for key: Vector2i in picks:
		if not picks[key].prop.is_solid():
			continue
		var placed: CosmeticPicker.Pick = _place(plan, key, picks[key], library)
		if placed != null:
			out[key] = placed
			boxes[key] = box_of(plan, key, placed)
		else:
			out.erase(key)
	if boxes.is_empty():
		return out
	var walls: Array[Rect2] = plan.world_walls()
	walls.append_array(plan.find_boxes())
	var bare: WalkGrid = _flooded(plan, walls)
	# All of them at once first: nearly every room is fine, and a grid costs time at every room load.
	if _leaves_ways_open(plan, bare, walls + boxes.values()):
		return out
	for key: Vector2i in boxes:
		walls.append(boxes[key])
		if not _leaves_ways_open(plan, bare, walls):
			walls.pop_back()
			out.erase(key)
	return out


## [param pick] where its box is clear, or moved a little aside to where it is; null when there is no such place.
static func _place(plan: RoomPlan, key: Vector2i, pick: CosmeticPicker.Pick, library: CosmeticPropLibrary) -> CosmeticPicker.Pick:
	if is_clear(plan, box_of(plan, key, pick), library):
		return pick
	var section: SectionInfo = plan.placed[key.x].info
	for reach: float in NUDGES:
		for i: int in 8:
			var moved := CosmeticPicker.Pick.new()
			moved.prop = pick.prop
			moved.jitter = pick.jitter + Vector2.from_angle(TAU * i / 8.0) * reach
			var local: Rect2 = pick.prop.foot_box(section.cosmetics[key.y].pos + moved.jitter)
			if section.floors.any(func(ground: Rect2) -> bool: return ground.encloses(local)) \
					and not section.walls.any(func(wall: Rect2) -> bool: return wall.intersects(local)) \
					and is_clear(plan, box_of(plan, key, moved), library):
				return moved
	return null


## The foot box of a pick, in room coordinates (x, z).
static func box_of(plan: RoomPlan, key: Vector2i, pick: CosmeticPicker.Pick) -> Rect2:
	var placed: RoomPlan.Placed = plan.placed[key.x]
	return pick.prop.foot_box(placed.world(placed.info.cosmetics[key.y].pos) + pick.jitter)


## True when [param box] keeps the distances of [param library] to everything the witch uses and every enemy's body.
static func is_clear(plan: RoomPlan, box: Rect2, library: CosmeticPropLibrary) -> bool:
	var rects: Array[Rect2] = [box]
	if FindPicker.distance_to(rects, plan.spawn) < library.clear_spawn:
		return false
	if plan.find != null and plan.find.covers().any(func(cover: Rect2) -> bool:
			return cover.grow(library.clear_find).intersects(box)):
		return false
	for i: int in plan.placed.size():
		var p: RoomPlan.Placed = plan.placed[i]
		var bodies: Array[Rect2] = []
		for door: SectionInfo.Door in p.info.doors:
			if gate_lane(p.world(door.pos), p.world(door.front), library.clear_gate).intersects(box):
				return false
			if door.has_guard:
				bodies.append(_body(p.world(door.guard_pos), door.guard_body))
		for k: int in p.info.optionals.size():
			if plan.optional_picks.has(Vector2i(i, k)):
				bodies.append(_body(p.world(p.info.optionals[k].pos), p.info.optionals[k].body))
		if p.info.bosses > 0:
			bodies.append(_body(p.world(p.info.boss), p.info.boss_body))
		if p.info.minibosses > 0:
			bodies.append(_body(p.world(p.info.miniboss), p.info.miniboss_body))
		if bodies.any(func(body: Rect2) -> bool: return body.grow(library.clear_enemy).intersects(box)):
			return false
		if p.info.has_feature and FindPicker.distance_to(rects, p.world(p.info.feature)) < library.clear_feature:
			return false
		if p.info.pentagrams > 0 and FindPicker.distance_to(rects, p.world(p.info.pentagram)) < library.clear_feature:
			return false
		for k: int in p.info.spots.size():
			var key := Vector2i(i, k)
			var wanted: float = library.clear_well if key == plan.well else library.clear_spot
			if plan.kept_spots.has(key) and FindPicker.distance_to(rects, p.world(p.info.spots[k].pos)) < wanted:
				return false
	return true


## The ground before a gate: from the door at [param pos] to a step behind [param front], where the witch uses it,
## [param half] metres to each side.
static func gate_lane(pos: Vector2, front: Vector2, half: float) -> Rect2:
	var end: Vector2 = front + pos.direction_to(front)
	var side: Vector2 = pos.direction_to(front).orthogonal().abs() * half
	return Rect2(pos, Vector2.ZERO).expand(end).grow_individual(side.x, side.y, side.x, side.y)


static func _body(at: Vector2, size: Vector2) -> Rect2:
	return Rect2(at - size * 0.5, size)


static func _flooded(plan: RoomPlan, walls: Array[Rect2]) -> WalkGrid:
	var grid := WalkGrid.new(plan.world_floors(), walls)
	grid.flood(plan.spawn)
	return grid


static func _leaves_ways_open(plan: RoomPlan, bare: WalkGrid, walls: Array) -> bool:
	var typed: Array[Rect2] = []
	typed.assign(walls)
	var grid: WalkGrid = _flooded(plan, typed)
	return grid.largest_cut_off(bare) <= POCKET_CELLS and RoomPlanCheck.reach_problems(plan, grid).is_empty()
