class_name EdgeFogPlan
extends RefCounted
## Node-free rule of the dungeon's edge fog: which walls stand at the floor's edge and how far the fog over each
## reaches. Fog only spreads over floor, never out over the pit. A wall with floor on every side is an inner wall:
## it gets no fog and stays drawn. A wall on the far side (towards -y) has the room's fog, one at the left or right the
## fog of the sides (none in the pale biomes), one on the near side never any: [FloorEdge] hangs there. Rects are in world
## x/z (Rect2 y = world z).

enum Place { FAR, SIDE, NEAR }

## How far past a wall's side the floor is looked for, in metres.
const PROBE := 0.25
## How far the fog of the sides hangs over the floor's near border, in metres: the sheets lie a little above the floor,
## so seen from the front one ending on the border would leave a line of lit floor.
const NEAR_OVERLAP := 0.06
const SIDES: Array[Vector2] = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]


## The fog over one wall at the edge.
class Patch:
	extends RefCounted
	## The wall itself: fully dark.
	var core: Rect2
	## What the fog covers: the wall grown over the floor next to it.
	var cover: Rect2
	var side: Place = Place.FAR


class Plan:
	extends RefCounted
	var patches: Array[Patch] = []
	## Indices into the walls given: the inner ones.
	var inner: PackedInt32Array = PackedInt32Array()


## The fog reaches [param reach] metres from a far wall and [param side_reach] from one at the left or right (below 0:
## the same).
static func plan(walls: Array[Rect2], floors: Array[Rect2], reach: float, side_reach: float = -1.0) -> Plan:
	if side_reach < 0.0:
		side_reach = reach
	var result := Plan.new()
	for i: int in walls.size():
		var wall: Rect2 = walls[i]
		if SIDES.all(func(way: Vector2) -> bool: return _goes_on(wall, way, floors)):
			result.inner.append(i)
			continue
		var side: Place = _side_of(wall, floors)
		result.patches.append(_patch(wall, side, floors, side_reach if side == Place.SIDE else reach))
		if side != Place.NEAR:
			continue
		# A near wall running into the floor's corner: its end is where the fog of the side comes down to.
		var deep: float = minf(wall.size.x, wall.size.y)
		for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT]:
			if not _goes_on(wall, way, floors):
				var x: float = wall.position.x if way == Vector2.LEFT else wall.end.x - deep
				result.patches.append(_patch(Rect2(x, wall.position.y, deep, wall.size.y), Place.SIDE, floors, side_reach))
	return result


static func _patch(core: Rect2, side: Place, floors: Array[Rect2], reach: float) -> Patch:
	var patch := Patch.new()
	patch.core = core
	patch.side = side
	patch.cover = core
	for way: Vector2 in SIDES:
		# Along the edge the fog runs on past the wall's ends, so neighbouring walls join without a seam.
		if _goes_on(core, way, floors):
			patch.cover = patch.cover.expand(core.get_center() + way * (core.size * 0.5 + Vector2.ONE * reach))
	if side == Place.SIDE and not _goes_on(core, Vector2.DOWN, floors):
		# Down to the near border, wherever the wall itself ends, and not over the drop drawn below it.
		var border: float = -INF
		for rect: Rect2 in floors:
			if rect.intersects(core):
				border = maxf(border, rect.end.y)
		if border > patch.cover.position.y:
			patch.cover.end.y = border + NEAR_OVERLAP
	return patch


## Which side of the floor the wall is on. One along z with nothing to its left or right is a side wall, also where it
## ends at a far corner. Else one with nothing north of it is far. Of the rest, a corner post and one that runs in from
## the left or right border with floor on both long sides belong to the side, any other is near.
static func _side_of(wall: Rect2, floors: Array[Rect2]) -> Place:
	var at_side: bool = not (_goes_on(wall, Vector2.LEFT, floors) and _goes_on(wall, Vector2.RIGHT, floors))
	if at_side and wall.size.y > wall.size.x:
		return Place.SIDE
	if not _goes_on(wall, Vector2.UP, floors):
		return Place.FAR
	if at_side and (is_equal_approx(wall.size.x, wall.size.y) or _goes_on(wall, Vector2.DOWN, floors)):
		return Place.SIDE
	return Place.NEAR


## True when there is floor just past the middle of the wall's side towards [param way].
static func _goes_on(wall: Rect2, way: Vector2, floors: Array[Rect2]) -> bool:
	return _on_floor(wall.get_center() + way * (wall.size * 0.5 + Vector2.ONE * PROBE), floors)


static func _on_floor(at: Vector2, floors: Array[Rect2]) -> bool:
	for rect: Rect2 in floors:
		if rect.has_point(at):
			return true
	return false
