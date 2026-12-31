class_name FloorEdgePlan
extends RefCounted
## Node-free rule of the floor's edge ([FloorEdge]): where the floor ends towards the camera or at its left or right,
## and where the drawings hanging there go. Rects are in world x/z (Rect2 y = world z, so the near side is +y). Nothing
## hangs on the far side: the low wall row stands there; its runs are only for what sticks out of the fog
## ([method through_fog]). Looks only: the floor rects stay what is walked on.

enum Edge { NEAR, LEFT, RIGHT, FAR }

## Metres within which two floor borders count as the same line.
const EPS := 0.01
## Metres of border per width of the ragged lip ([method lip_widths]).
const LIP_STEP := 0.125
## Metres over which the lip narrows to nothing at both ends of a run.
const LIP_TAPER := 0.3


## One straight piece of the floor's border with nothing beyond it.
class Run:
	extends RefCounted
	var side: Edge
	## The line it lies on: z for a near or far run, x for a side run.
	var line: float = 0.0
	## Its ends along the line: x for a near or far run, z (north first) for a side run.
	var from: float = 0.0
	var to: float = 0.0

	## The point of the run at [param along], moved [param inward] metres onto the floor.
	func point(along: float, inward: float = 0.0) -> Vector2:
		match side:
			Edge.NEAR:
				return Vector2(along, line - inward)
			Edge.LEFT:
				return Vector2(line + inward, along)
			Edge.FAR:
				return Vector2(along, line + inward)
		return Vector2(line - inward, along)


## The border runs of [param floors] on [param sides], without what touches a rect of [param keep_clear] (the gates in
## use).
static func runs(floors: Array[Rect2], keep_clear: Array[Rect2] = [],
		sides: Array[Edge] = [Edge.NEAR, Edge.LEFT, Edge.RIGHT]) -> Array[Run]:
	var found: Array[Run] = []
	for side: Edge in sides:
		# line -> the stretches of it that are open
		var lines: Dictionary[float, Array] = {}
		for rect: Rect2 in floors:
			var across: Vector2 = _across(rect, side)
			var line: float = snappedf(across.x if side in [Edge.LEFT, Edge.FAR] else across.y, EPS)
			var open: Array[Vector2] = [_span(rect, side)]
			for other: Rect2 in floors:
				if _goes_on(other, side, line):
					open = _without(open, _span(other, side))
			for gate: Rect2 in keep_clear:
				if _across(gate, side).x <= line + EPS and _across(gate, side).y >= line - EPS:
					open = _without(open, _span(gate, side))
			if not lines.has(line):
				lines[line] = []
			lines[line].append_array(open)
		for line: float in lines:
			for span: Vector2 in _joined(lines[line]):
				var run := Run.new()
				run.side = side
				run.line = line
				run.from = span.x
				run.to = span.y
				found.append(run)
	return found


## Those of [param all] that are not the border of one of [param rows]: a round floor ([RoundFloor]) is drawn along its
## circle, not along the steps of its rows.
static func without_rows(all: Array[Run], rows: Array[Rect2]) -> Array[Run]:
	if rows.is_empty():
		return all
	return all.filter(func(run: Run) -> bool:
			var inside: Vector2 = run.point((run.from + run.to) * 0.5, 0.05)
			return not rows.any(func(row: Rect2) -> bool: return row.has_point(inside)))


## Where the pieces, [param width] metres wide, of a near run start: side by side and never past its ends, overlapping
## where the length is no whole number of them. A run shorter than one piece gets one, to be cut off.
static func tile_starts(from: float, to: float, width: float = 1.0) -> PackedFloat32Array:
	var starts := PackedFloat32Array()
	var count: int = ceili((to - from) / width - EPS)
	if count <= 1:
		starts.append(from)
		return starts
	var step: float = (to - from - width) / float(count - 1)
	for i: int in count:
		starts.append(from + step * i)
	return starts


## The metres of a near run each [param width] metres wide piece of the thick band covers, as (from, to): on whole pieces
## from the run's start, so the drawings meet without a seam; the last one is cut off at the run's end.
static func band_spans(from: float, to: float, width: float = 1.0) -> PackedVector2Array:
	var spans := PackedVector2Array()
	for i: int in ceili((to - from) / width - EPS):
		spans.append(Vector2(from + width * i, minf(from + width * (i + 1), to)))
	return spans


## How much of the band's thickness is left at [param along] of a near run, 0 to 1: all of it, but towards an end that sinks
## into fog ([param fog_from], [param fog_to]) the underside rises over [param rise] metres to the share [param end].
static func band_share(along: float, run: Run, fog_from: bool, fog_to: bool, rise: float, end: float) -> float:
	var away: float = INF
	if fog_from:
		away = along - run.from
	if fog_to:
		away = minf(away, run.to - along)
	if rise <= 0.0 or away >= rise:
		return 1.0
	return lerpf(end, 1.0, smoothstep(0.0, 1.0, away / rise))


## Points along a run, [param spacing] metres apart at most, each moved up to [param jitter] of the spacing.
static func spread(from: float, to: float, spacing: float, jitter: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var points := PackedFloat32Array()
	var count: int = maxi(1, ceili((to - from) / maxf(spacing, 0.1) - EPS))
	var step: float = (to - from) / float(count)
	for i: int in count:
		points.append(from + step * (i + 0.5 + rng.randf_range(-jitter, jitter)))
	return points


## Where plants and stones stick out of the fog along [param edges]: one spot per [param spacing] metres, of which
## [param chance] is used, [param inward] metres (least, most) from the border; always on [param floors], outside
## [param blocked] and outside the [param clear] circles (x, y, z = radius).
static func through_fog(edges: Array[Run], floors: Array[Rect2], blocked: Array[Rect2], clear: Array[Vector3],
		inward: Vector2, spacing: float, chance: float, rng: RandomNumberGenerator) -> PackedVector2Array:
	var points := PackedVector2Array()
	for run: Run in edges:
		for along: float in spread(run.from, run.to, spacing, 0.45, rng):
			var at: Vector2 = run.point(along, rng.randf_range(inward.x, inward.y))
			if rng.randf() >= chance or not floors.any(func(r: Rect2) -> bool: return r.has_point(at)) \
					or blocked.any(func(r: Rect2) -> bool: return r.has_point(at)) \
					or clear.any(func(c: Vector3) -> bool: return at.distance_to(Vector2(c.x, c.y)) < c.z):
				continue
			points.append(at)
	return points


## How far the floor's drawing runs out past a border [param length] metres long: one width per [constant LIP_STEP],
## 0 to [param most] metres, in whole pixels, irregular and narrowing to nothing at both ends. The same [param seed_value]
## always gives the same outline.
static func lip_widths(length: float, most: float, seed_value: int) -> PackedFloat32Array:
	var widths := PackedFloat32Array()
	for i: int in ceili(length / LIP_STEP - EPS):
		var along: float = (i + 0.5) * LIP_STEP
		var wide: float = _noise(along / 0.8, seed_value) * 1.5 - 0.3 + (_noise(along / 0.27, seed_value + 1) - 0.5) * 0.8
		var taper: float = clampf(minf(along, length - along) / LIP_TAPER, 0.0, 1.0)
		widths.append(floorf(clampf(wide, 0.0, 1.0) * taper * most * 32.0) / 32.0)
	return widths


## Reseeded for every value: making one each time costs more than the value.
static var _noise_rng := RandomNumberGenerator.new()


## Smooth noise from 0 to 1 along a line.
static func _noise(at: float, seed_value: int) -> float:
	var whole: int = floori(at)
	var rng: RandomNumberGenerator = _noise_rng
	rng.seed = hash([seed_value, whole])
	var first: float = rng.randf()
	rng.seed = hash([seed_value, whole + 1])
	return lerpf(first, rng.randf(), smoothstep(0.0, 1.0, at - whole))


## The floor's corners towards the camera: where a near run ends on a side run. x, y = the corner; z = -1 left, 1 right.
static func corners(all: Array[Run]) -> Array[Vector3]:
	var found: Array[Vector3] = []
	for near: Run in all:
		if near.side != Edge.NEAR:
			continue
		for other: Run in all:
			if other.side == Edge.NEAR or absf(other.to - near.line) > EPS:
				continue
			var x: float = near.from if other.side == Edge.LEFT else near.to
			if absf(other.line - x) <= EPS:
				found.append(Vector3(x, near.line, -1.0 if other.side == Edge.LEFT else 1.0))
	return found


## The stretch of [param rect] along a run of [param side].
static func _span(rect: Rect2, side: Edge) -> Vector2:
	return Vector2(rect.position.x, rect.end.x) if side in [Edge.NEAR, Edge.FAR] else Vector2(rect.position.y, rect.end.y)


## The reach of [param rect] across a run of [param side].
static func _across(rect: Rect2, side: Edge) -> Vector2:
	return Vector2(rect.position.y, rect.end.y) if side in [Edge.NEAR, Edge.FAR] else Vector2(rect.position.x, rect.end.x)


## True when [param rect] is floor just past [param line] on [param side].
static func _goes_on(rect: Rect2, side: Edge, line: float) -> bool:
	var across: Vector2 = _across(rect, side)
	if side in [Edge.LEFT, Edge.FAR]:
		return across.x < line - EPS and across.y >= line - EPS
	return across.x <= line + EPS and across.y > line + EPS


static func _without(spans: Array[Vector2], cut: Vector2) -> Array[Vector2]:
	var left: Array[Vector2] = []
	for span: Vector2 in spans:
		if cut.y <= span.x + EPS or cut.x >= span.y - EPS:
			left.append(span)
			continue
		if cut.x > span.x + EPS:
			left.append(Vector2(span.x, cut.x))
		if cut.y < span.y - EPS:
			left.append(Vector2(cut.y, span.y))
	return left


## The spans with those that touch or overlap made one.
static func _joined(spans: Array) -> Array[Vector2]:
	var sorted: Array = spans.duplicate()
	sorted.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var joined: Array[Vector2] = []
	for span: Vector2 in sorted:
		if not joined.is_empty() and span.x <= joined[-1].y + EPS:
			joined[-1] = Vector2(joined[-1].x, maxf(joined[-1].y, span.y))
		else:
			joined.append(span)
	return joined
