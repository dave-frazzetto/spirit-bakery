class_name AbyssPlan
extends RefCounted
## Node-free rule of what stands in the abyss round a platform ([member AbyssLook.round_platform], built by
## [CaveBackdrop]): one red glow for every stretch of the floor's edge, with rocks in front of it that show as dark
## shapes, and places for spires in every gap round the floor. The glows and their rocks lie below the floor and beside
## it, so they are never drawn over the platform; how high a spire may reach is [CaveBackdrop]'s rule. Rects are in world x/z (Rect2 y = world z, so the near side is +y).

const ALL_SIDES: Array[FloorEdgePlan.Edge] = [FloorEdgePlan.Edge.NEAR, FloorEdgePlan.Edge.LEFT, FloorEdgePlan.Edge.RIGHT,
		FloorEdgePlan.Edge.FAR]
## The exploring camera looks down at a slant, so what lies deep is seen past the edge only when it stands further out:
## metres to move for each metre of depth, per side.
const SIGHT: Dictionary[FloorEdgePlan.Edge, Vector2] = {
	FloorEdgePlan.Edge.NEAR: Vector2(0.0, -0.6),
	FloorEdgePlan.Edge.LEFT: Vector2(-0.5, -1.0),
	FloorEdgePlan.Edge.RIGHT: Vector2(0.5, -1.0),
	FloorEdgePlan.Edge.FAR: Vector2(0.0, -1.5),
}
## Nothing stands closer to the floor than this, in metres: further in, the platform would hide it.
const CLEAR := 1.5
## Two glows are never closer than this share of [member AbyssLook.glow_every].
const APART := 0.6
## How far off the near edge a glow lies at least, in metres: the cliff under that edge is in plain view.
const NEAR_CLEAR := 2.5
## A glow is at most this many times as wide as it is far from the floor, so the cliffs never cut it off in a hard line.
const WIDEST := 2.2


class Glow:
	extends RefCounted
	var at: Vector2
	## Metres below the floor.
	var depth: float
	## Metres across.
	var size: float
	## The rocks in front of it: x, z and how many metres below the floor the tip is.
	var rocks: PackedVector3Array


## The glows round [param floors], the same for the same state of [param rng].
static func glows(floors: Array[Rect2], look: AbyssLook, rng: RandomNumberGenerator) -> Array[Glow]:
	var found: Array[Glow] = []
	for run: FloorEdgePlan.Run in FloorEdgePlan.runs(floors, [], ALL_SIDES):
		for along: float in FloorEdgePlan.spread(run.from, run.to, look.glow_every, 0.35, rng):
			var glow := Glow.new()
			glow.depth = maxf(rng.randf_range(look.glow_depth.x, look.glow_depth.y), 0.5)
			glow.size = look.pit_glow_size * rng.randf_range(0.5, 1.0)
			glow.at = run.point(along, -rng.randf_range(look.glow_off.x, look.glow_off.y)) + SIGHT[run.side] * glow.depth
			if run.side == FloorEdgePlan.Edge.NEAR:
				# Right under the near edge the cliff hides what lies behind it.
				glow.at.y = maxf(glow.at.y, run.line + NEAR_CLEAR)
			var away: float = distance_to_floor(glow.at, floors)
			glow.size = minf(glow.size, away * WIDEST)
			if away < CLEAR or found.any(func(other: Glow) -> bool:
					return other.at.distance_to(glow.at) < look.glow_every * APART):
				continue
			_add_rocks(glow, floors, look.glow_rocks, rng)
			found.append(glow)
	return found


## Rocks standing in [param glow], a little towards the camera, so their upper part is seen against it.
static func _add_rocks(glow: Glow, floors: Array[Rect2], count: int, rng: RandomNumberGenerator) -> void:
	for i: int in count:
		var height: float = glow.depth * rng.randf_range(0.35, 0.8)
		var side: float = (float(i) + rng.randf_range(0.2, 0.8)) / float(count) - 0.5
		var at: Vector2 = glow.at + Vector2(side * glow.size * 0.6, height * 0.6)
		if distance_to_floor(at, floors) >= CLEAR:
			glow.rocks.append(Vector3(at.x, at.y, glow.depth - height))


## Up to [param count] places between [param near] and [param far] metres from the floor, also in the gaps between two
## arms of a room.
static func spires(floors: Array[Rect2], count: int, near: float, far: float, rng: RandomNumberGenerator) -> PackedVector2Array:
	var places := PackedVector2Array()
	if floors.is_empty():
		return places
	var area: Rect2 = floors[0]
	for floor_rect: Rect2 in floors:
		area = area.merge(floor_rect)
	area = area.grow(far)
	for i: int in count:
		for attempt: int in 8:
			var at := Vector2(rng.randf_range(area.position.x, area.end.x), rng.randf_range(area.position.y, area.end.y))
			var away: float = distance_to_floor(at, floors)
			if away >= near and away <= far:
				places.append(at)
				break
	return places


## Metres from [param at] to the nearest of [param floors] (0 on one).
static func distance_to_floor(at: Vector2, floors: Array[Rect2]) -> float:
	var nearest: float = INF
	for floor_rect: Rect2 in floors:
		nearest = minf(nearest, at.distance_squared_to(at.clamp(floor_rect.position, floor_rect.end)))
	return sqrt(nearest)
