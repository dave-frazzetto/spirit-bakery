class_name FloorEdgePlan
extends RefCounted
## Node-free rule of the floor's edge ([FloorEdge]): where the floor ends towards the camera or at its left or right,
## and where the drawings hanging there go. Rects are in world x/z (Rect2 y = world z, so the near side is +y). The far
## side gets nothing: the low wall row stands there. Looks only, outward only: the floor rects stay what is walked on.

enum Edge { NEAR, LEFT, RIGHT }

## Metres within which two floor borders count as the same line.
const EPS := 0.01


## One straight piece of the floor's border with nothing beyond it.
class Run:
	extends RefCounted
	var side: Edge
	## The line it lies on: z for a near run, x for a side run.
	var line: float = 0.0
	## Its ends along the line: x for a near run, z (north first) for a side run.
	var from: float = 0.0
	var to: float = 0.0

	## The point of the run at [param along], moved [param inward] metres onto the floor.
	func point(along: float, inward: float = 0.0) -> Vector2:
		match side:
			Edge.NEAR:
				return Vector2(along, line - inward)
			Edge.LEFT:
				return Vector2(line + inward, along)
		return Vector2(line - inward, along)


## The border runs of [param floors] on the three open sides, without what touches a rect of [param keep_clear] (the
## gates in use).
static func runs(floors: Array[Rect2], keep_clear: Array[Rect2] = []) -> Array[Run]:
	var found: Array[Run] = []
	for side: Edge in [Edge.NEAR, Edge.LEFT, Edge.RIGHT]:
		# line -> the stretches of it that are open
		var lines: Dictionary[float, Array] = {}
		for rect: Rect2 in floors:
			var line: float = rect.end.y if side == Edge.NEAR else (rect.position.x if side == Edge.LEFT else rect.end.x)
			line = snappedf(line, EPS)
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


## Points along a run, [param spacing] metres apart at most, each moved up to [param jitter] of the spacing.
static func spread(from: float, to: float, spacing: float, jitter: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var points := PackedFloat32Array()
	var count: int = maxi(1, ceili((to - from) / maxf(spacing, 0.1) - EPS))
	var step: float = (to - from) / float(count)
	for i: int in count:
		points.append(from + step * (i + 0.5 + rng.randf_range(-jitter, jitter)))
	return points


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
	return Vector2(rect.position.x, rect.end.x) if side == Edge.NEAR else Vector2(rect.position.y, rect.end.y)


## The reach of [param rect] across a run of [param side].
static func _across(rect: Rect2, side: Edge) -> Vector2:
	return Vector2(rect.position.y, rect.end.y) if side == Edge.NEAR else Vector2(rect.position.x, rect.end.x)


## True when [param rect] is floor just past [param line] on [param side].
static func _goes_on(rect: Rect2, side: Edge, line: float) -> bool:
	var across: Vector2 = _across(rect, side)
	if side == Edge.LEFT:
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
