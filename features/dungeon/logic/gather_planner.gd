class_name GatherPlanner
extends RefCounted
## Which gathering spots of a planned room stay, where its well goes and how often each spot can be used (ADR
## one-press-gives-one-ingredient-and-a-room-s-spots-share-its-total). [RoomGenerator] calls it last. Node-free, seeded.
##
## One spot at the entrance, the one by the feature, and the rest where exploring is rewarded: off the way to the doors
## (or to the boss), in dead ends, and far from each other. The room's total ([member RoomStage.gather_total]) is then
## dealt out as uses. With too few places the spots left take more uses each, up to the limit; what still does not fit is
## [method RoomPlan.gather_shortfall]. It never costs the room its seed.


static func decide(plan: RoomPlan, stage: RoomStage, settings: GenerationSettings, rng: RandomNumberGenerator) -> void:
	var entrance: Array[Vector2i] = []
	var kept: Array[Vector2i] = []
	var others: Array[Vector2i] = []
	for i: int in plan.placed.size():
		var info: SectionInfo = plan.placed[i].info
		for k: int in info.spots.size():
			if info.has_role("entry"):
				entrance.append(Vector2i(i, k))
			elif info.spots[k].always:
				kept.append(Vector2i(i, k))
			else:
				others.append(Vector2i(i, k))
	if not entrance.is_empty():
		var near: Array[Vector2i] = entrance.filter(func(key: Vector2i) -> bool:
			return plan.spot_position(key).distance_to(plan.spawn) <= RoomPlanCheck.SPAWN_SPOT_RADIUS)
		var from: Array[Vector2i] = near if not near.is_empty() else entrance
		kept.push_front(from[rng.randi_range(0, from.size() - 1)])
	# The well first: it stands on a place of its own, and the spots keep their distance to it.
	if rng.randf() < stage.well_chance:
		var candidates: Array[Vector2i] = others.filter(func(key: Vector2i) -> bool:
			return plan.placed[key.x].info.spots[key.y].flag)
		if not candidates.is_empty():
			plan.well = candidates[rng.randi_range(0, candidates.size() - 1)]
			plan.kept_spots[plan.well] = true
			others.erase(plan.well)
	plan.gather_total = maxi(RoomStage.roll(stage.gather_total, rng), 1)
	var wanted: int = maxi(RoomStage.roll(stage.gather_spots, rng), kept.size())
	_spread(plan, kept, others, wanted, settings, rng)
	# A total too small to use every spot once leaves the last ones out.
	var least: int = maxi(settings.spot_uses.x, 1)
	@warning_ignore("integer_division")
	kept.resize(mini(kept.size(), maxi(plan.gather_total / least, 1)))
	var uses: Array[int] = split_uses(plan.gather_total, kept.size(), settings.spot_uses, rng)
	for n: int in kept.size():
		plan.kept_spots[kept[n]] = true
		plan.spot_uses[kept[n]] = uses[n]


## [param total] uses dealt at random over [param count] spots, each between [param bounds]' x and y. The sum is
## [param total] whenever that is possible, else as near as the bounds allow.
static func split_uses(total: int, count: int, bounds: Vector2i, rng: RandomNumberGenerator) -> Array[int]:
	var least: int = maxi(mini(bounds.x, bounds.y), 1)
	var most: int = maxi(maxi(bounds.x, bounds.y), 1)
	var uses: Array[int] = []
	var open: Array[int] = []
	for i: int in count:
		uses.append(least)
		if least < most:
			open.append(i)
	var left: int = total - least * count
	while left > 0 and not open.is_empty():
		var at: int = rng.randi_range(0, open.size() - 1)
		uses[open[at]] += 1
		left -= 1
		if uses[open[at]] >= most:
			open.remove_at(at)
	return uses


## Per section of [param plan]: how many sections it lies off the ways from the entrance to the doors (in the final room to the
## boss); 0 on such a way.
static func detours(plan: RoomPlan) -> Array[int]:
	var on_way: Dictionary[int, bool] = {0: true}
	for i: int in plan.placed.size():
		if not plan.placed[i].info.doors.is_empty() or i == plan.boss_index:
			for index: int in plan.way_to(i):
				on_way[index] = true
	var out: Array[int] = []
	# A section always comes after the one it was joined to.
	for i: int in plan.placed.size():
		out.append(0 if on_way.has(i) else out[plan.placed[i].parent] + 1)
	return out


## Moves the best of [param others] to [param kept], one at a time, until it holds [param wanted] (or none is left).
static func _spread(plan: RoomPlan, kept: Array[Vector2i], others: Array[Vector2i], wanted: int,
		settings: GenerationSettings, rng: RandomNumberGenerator) -> void:
	var off_way: Array[int] = detours(plan)
	var worth: Dictionary[Vector2i, float] = {}
	for key: Vector2i in others:
		var points: float = settings.spot_side_worth * mini(off_way[key.x], settings.spot_side_max)
		if plan.placed[key.x].info.has_role("chamber"):
			points += settings.spot_dead_end_worth
		worth[key] = points + rng.randf() * settings.spot_variety
	var standing: Array[Vector2i] = kept.duplicate()
	if plan.well.x >= 0:
		standing.append(plan.well)
	while kept.size() < wanted and not others.is_empty():
		var best: Vector2i = others[0]
		var best_score: float = -INF
		for key: Vector2i in others:
			var nearest: float = settings.spot_spread_distance
			for other: Vector2i in standing:
				nearest = minf(nearest, plan.spot_position(key).distance_to(plan.spot_position(other)))
			var score: float = worth[key] + settings.spot_spread_worth * nearest / settings.spot_spread_distance
			if score > best_score:
				best = key
				best_score = score
		others.erase(best)
		kept.append(best)
		standing.append(best)
