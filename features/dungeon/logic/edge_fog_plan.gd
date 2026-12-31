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
## The shortest stretch of an edge wall worth drawing where it runs on into the room, in metres.
const SHORTEST_PART := 0.75
## Metres a gate's opening is kept free of fog in front of it, how much narrower than its frame that is at each end, and
## over how many metres the fog comes back beside it.
const GATE_FRONT := 2.0
const GATE_FRAME := 0.3
const GATE_FADE := 0.8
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


## The stretches of [param wall], which stands at the edge, with floor on both of its long sides: there it has run on into
## the room, out of the fog, so it is drawn like an inner wall. Without that it would stop the witch unseen.
static func parts_on_floor(wall: Rect2, floors: Array[Rect2]) -> Array[Rect2]:
	var along_x: bool = wall.size.x > wall.size.y
	var from: float = wall.position.x if along_x else wall.position.y
	var to: float = wall.end.x if along_x else wall.end.y
	var before: float = (wall.position.y if along_x else wall.position.x) - PROBE
	var after: float = (wall.end.y if along_x else wall.end.x) + PROBE
	# Where either side changes; between two of these both are the same all along.
	var cuts: Array[float] = [from, to]
	for rect: Rect2 in floors:
		for at: float in ([rect.position.x, rect.end.x] if along_x else [rect.position.y, rect.end.y]):
			if at > from and at < to:
				cuts.append(at)
	cuts.sort()
	var parts: Array[Rect2] = []
	var start: float = INF
	for i: int in cuts.size():
		var open := false
		if i + 1 < cuts.size():
			var middle: float = (cuts[i] + cuts[i + 1]) * 0.5
			open = [before, after].all(func(side: float) -> bool:
					return _on_floor(Vector2(middle, side) if along_x else Vector2(side, middle), floors))
		if open:
			start = minf(start, cuts[i])
		elif start < INF:
			if cuts[i] - start >= SHORTEST_PART:
				parts.append(Rect2(start, wall.position.y, cuts[i] - start, wall.size.y) if along_x \
						else Rect2(wall.position.x, start, wall.size.x, cuts[i] - start))
			start = INF
	return parts


## The distances round [param borders], up to [param reach] metres from them (empty without any); in front of the
## openings of [param gates] they are [param reach], so no fog drifts in from beside them. Every border and floor only
## touches the points near it: rooms are large, and this runs while one loads.
## [param rounds] are the round floors, whose fog follows their circle: leave their rows out of [param floors].
static func field(borders: Array[FloorEdgePlan.Run], floors: Array[Rect2], reach: float,
		gates: Array[Rect2] = [], rounds: Array[RoundFloor] = []) -> Field:
	var result := Field.new()
	if borders.is_empty() and rounds.is_empty():
		return result
	var lines: Array[Rect2] = []
	for run: FloorEdgePlan.Run in borders:
		var from: Vector2 = run.point(run.from)
		lines.append(Rect2(from, run.point(run.to) - from))
	var spans: Array[Rect2] = lines.duplicate()
	for round_floor: RoundFloor in rounds:
		spans.append(Rect2(round_floor.centre, Vector2.ZERO).grow(round_floor.radius))
	var area: Rect2 = spans[0]
	for span: Rect2 in spans:
		area = area.merge(span)
	area = area.grow(reach + STEP)
	result.origin = (area.position / STEP).floor() * STEP
	result.columns = ceili((area.end.x - result.origin.x) / STEP) + 1
	result.rows = ceili((area.end.y - result.origin.y) / STEP) + 1
	result.to_border = _distances(result, lines, reach)
	result.off_floor = _distances(result, floors, TURN)
	for round_floor: RoundFloor in rounds:
		_lay_round(result, round_floor, reach)
	if not gates.is_empty():
		var openings: Array[Rect2] = []
		for gate: Rect2 in gates:
			openings.append(gate.grow_individual(-GATE_FRAME, 0.0, -GATE_FRAME, GATE_FRONT))
		var to_gate: PackedFloat32Array = _distances(result, openings, GATE_FADE)
		for slot: int in to_gate.size():
			if to_gate[slot] < GATE_FADE:
				result.to_border[slot] = lerpf(reach, result.to_border[slot], to_gate[slot] / GATE_FADE)
	return result


## Brings the distances round [param round_floor] into [param on].
static func _lay_round(on: Field, round_floor: RoundFloor, reach: float) -> void:
	var span: Rect2 = Rect2(round_floor.centre, Vector2.ZERO).grow(round_floor.radius + reach)
	var low: Vector2 = (span.position - on.origin) / STEP
	var high: Vector2 = (span.end - on.origin) / STEP
	# Well inside the circle nothing changes but that it is floor.
	var middle: float = maxf(round_floor.edge_radius() - reach, 0.0)
	for row: int in range(maxi(ceili(low.y), 0), mini(floori(high.y), on.rows - 1) + 1):
		for column: int in range(maxi(ceili(low.x), 0), mini(floori(high.x), on.columns - 1) + 1):
			var slot: int = row * on.columns + column
			var at: Vector2 = on.point(column, row)
			if at.distance_squared_to(round_floor.centre) < middle * middle:
				on.off_floor[slot] = 0.0
				continue
			on.to_border[slot] = minf(on.to_border[slot], round_floor.to_fog(at))
			on.off_floor[slot] = minf(on.off_floor[slot], round_floor.off_floor(at))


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
	return _on_floor(wall.get_center() + way * (wall.size * 0.5 + Vector2.ONE * PROBE), floors)


static func _on_floor(at: Vector2, floors: Array[Rect2]) -> bool:
	return floors.any(func(rect: Rect2) -> bool: return rect.has_point(at))
