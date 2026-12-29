class_name EdgeFogPlan
extends RefCounted
## Node-free rules of the dungeon's edge fog: which walls stand at the floor's edge, and how far every point round the
## room is from the borders that sink into fog. The fog is drawn from those distances ([EdgeFog]), so it has no corners or
## ends of its own: it lies on the border, thins out over the floor and melts away over the pit. Rects are in world x/z
## (Rect2 y = world z).

## How far past a wall's side the floor is looked for, in metres.
const PROBE := 0.25
## Metres between two points of the field.
const STEP := 0.5
## Metres past the floor over which the fog goes from its reach over the floor to the one over the pit. The shader's too.
const TURN := 1.5
const SIDES: Array[Vector2] = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]


## The distances on a grid of points, [constant STEP] apart, row after row.
class Field:
	extends RefCounted
	var origin: Vector2
	var columns: int = 0
	var rows: int = 0
	## Metres to the nearest fogged border, never more than the reach asked for.
	var to_border: PackedFloat32Array
	## Metres to the floor, 0 on it, never more than [constant TURN].
	var off_floor: PackedFloat32Array

	func point(column: int, row: int) -> Vector2:
		return origin + Vector2(column, row) * STEP


## Indices of the [param walls] with floor on every side: no fog, they stay drawn.
static func inner_walls(walls: Array[Rect2], floors: Array[Rect2]) -> PackedInt32Array:
	var inner := PackedInt32Array()
	for i: int in walls.size():
		if SIDES.all(func(way: Vector2) -> bool: return _goes_on(walls[i], way, floors)):
			inner.append(i)
	return inner


## The distances round [param borders], up to [param reach] metres from them (empty without any). Every border and floor
## only touches the points near it: rooms are large, and this runs while one loads.
static func field(borders: Array[FloorEdgePlan.Run], floors: Array[Rect2], reach: float) -> Field:
	var result := Field.new()
	if borders.is_empty():
		return result
	var lines: Array[Rect2] = []
	for run: FloorEdgePlan.Run in borders:
		var from: Vector2 = run.point(run.from)
		lines.append(Rect2(from, run.point(run.to) - from))
	var area: Rect2 = lines[0]
	for line: Rect2 in lines:
		area = area.merge(line)
	area = area.grow(reach + STEP)
	result.origin = (area.position / STEP).floor() * STEP
	result.columns = ceili((area.end.x - result.origin.x) / STEP) + 1
	result.rows = ceili((area.end.y - result.origin.y) / STEP) + 1
	result.to_border = _distances(result, lines, reach)
	result.off_floor = _distances(result, floors, TURN)
	return result


## Metres from every point of [param on] to the nearest of [param rects], at most [param most].
static func _distances(on: Field, rects: Array[Rect2], most: float) -> PackedFloat32Array:
	var found := PackedFloat32Array()
	found.resize(on.columns * on.rows)
	found.fill(most)
	for rect: Rect2 in rects:
		var low: Vector2 = (rect.position - Vector2.ONE * most - on.origin) / STEP
		var high: Vector2 = (rect.end + Vector2.ONE * most - on.origin) / STEP
		for row: int in range(maxi(ceili(low.y), 0), mini(floori(high.y), on.rows - 1) + 1):
			var z: float = on.origin.y + row * STEP
			var dz: float = maxf(maxf(rect.position.y - z, z - rect.end.y), 0.0)
			for column: int in range(maxi(ceili(low.x), 0), mini(floori(high.x), on.columns - 1) + 1):
				var x: float = on.origin.x + column * STEP
				var dx: float = maxf(maxf(rect.position.x - x, x - rect.end.x), 0.0)
				var slot: int = row * on.columns + column
				found[slot] = minf(found[slot], sqrt(dx * dx + dz * dz))
	return found


## True when there is floor just past the middle of the wall's side towards [param way].
static func _goes_on(wall: Rect2, way: Vector2, floors: Array[Rect2]) -> bool:
	var at: Vector2 = wall.get_center() + way * (wall.size * 0.5 + Vector2.ONE * PROBE)
	return floors.any(func(rect: Rect2) -> bool: return rect.has_point(at))
