class_name FloorTilePlan
extends RefCounted
## Node-free rules of the drawn floor: which tile each 1 m square of the world grid shows (from the room seed)
## and where the floor ends. Rects are in world x/z (Rect2 y = world z, north = -y).


## A straight stretch of the floor's boundary.
class EdgeRun:
	extends RefCounted
	## The western or northern end.
	var from: Vector2
	## The eastern or southern end.
	var to: Vector2
	## Unit vector pointing off the floor.
	var outward: Vector2


const _VARIANT_SALT := 1
const _CHANCE_SALT := 2
const _PICK_SALT := 3
const _GROUP_SALT := 4
const _SUBSET_SALT := 5
const _MASK := 0xffffffff
## Slack for rects whose edges should meet but went through a transform.
const _EPSILON := 0.001


## The base tile (0 .. [param count] - 1) of the square [param cell].
static func variant(cell: Vector2i, seed_value: int, count: int) -> int:
	if count <= 1:
		return 0
	return _mix(cell, seed_value, _VARIANT_SALT) % count


## Which of [param weights] the room with [param seed_value] takes (an index; 0 when nothing weighs).
static func weighted(weights: PackedFloat32Array, seed_value: int) -> int:
	var total: float = 0.0
	for weight: float in weights:
		total += maxf(weight, 0.0)
	var roll: float = float(_mix(Vector2i.ZERO, seed_value, _GROUP_SALT)) / float(_MASK + 1) * total
	for i: int in weights.size():
		roll -= maxf(weights[i], 0.0)
		if roll < 0.0:
			return i
	return 0


## [param take] different indices out of 0 .. [param count] - 1 for the room with [param seed_value], in rising
## order (all of them when [param take] >= [param count]).
static func subset(count: int, take: int, seed_value: int) -> PackedInt32Array:
	var left: Array[int] = []
	left.assign(range(count))
	var picked: Array[int] = []
	while not left.is_empty() and picked.size() < take:
		picked.append(left.pop_at(_mix(Vector2i(picked.size(), count), seed_value, _SUBSET_SALT) % left.size()))
	picked.sort()
	return PackedInt32Array(picked)


## The overlay (0 .. [param count] - 1) of the square [param cell], -1 for none. [param chance] is the share of
## squares with one.
static func overlay(cell: Vector2i, seed_value: int, count: int, chance: float) -> int:
	if count <= 0 or float(_mix(cell, seed_value, _CHANCE_SALT)) / float(_MASK + 1) >= chance:
		return -1
	return _mix(cell, seed_value, _PICK_SALT) % count


## The world 1 m squares (by their north-west corner) that any floor overlaps, each once.
static func cells(floors: Array[Rect2]) -> Array[Vector2i]:
	var seen: Dictionary[Vector2i, bool] = {}
	for rect: Rect2 in floors:
		for y: int in range(floori(rect.position.y + _EPSILON), ceili(rect.end.y - _EPSILON)):
			for x: int in range(floori(rect.position.x + _EPSILON), ceili(rect.end.x - _EPSILON)):
				seen[Vector2i(x, y)] = true
	var found: Array[Vector2i] = []
	found.assign(seen.keys())
	return found


## True when the whole square [param cell] lies on floor (one rect or several together).
static func is_covered(cell: Vector2i, floors: Array[Rect2]) -> bool:
	var square := Rect2(Vector2(cell), Vector2.ONE)
	var parts: Array[Rect2] = []
	for rect: Rect2 in floors:
		var part: Rect2 = rect.intersection(square)
		if part.size.x > _EPSILON and part.size.y > _EPSILON:
			if part.size.x >= 1.0 - _EPSILON and part.size.y >= 1.0 - _EPSILON:
				return true
			parts.append(part)
	if parts.is_empty():
		return false
	var xs: PackedInt32Array = _lines(parts, 0, [square.position.x, square.end.x])
	var ys: PackedInt32Array = _lines(parts, 1, [square.position.y, square.end.y])
	return not _filled(parts, xs, ys).has(0)


## The boundary of the union of [param floors]: edges shared by touching or overlapping rects are not part of it,
## and contiguous collinear pieces that face the same way are one run.
static func edge_runs(floors: Array[Rect2]) -> Array[EdgeRun]:
	var runs: Array[EdgeRun] = []
	if floors.is_empty():
		return runs
	var xs: PackedInt32Array = _lines(floors, 0, [])
	var ys: PackedInt32Array = _lines(floors, 1, [])
	var filled: PackedByteArray = _filled(floors, xs, ys)
	_collect_runs(runs, filled, xs, ys, false)
	_collect_runs(runs, filled, xs, ys, true)
	return runs


## Walks every grid line in one direction. [param vertical] lines have a constant x, the others a constant y.
static func _collect_runs(runs: Array[EdgeRun], filled: PackedByteArray, xs: PackedInt32Array,
		ys: PackedInt32Array, vertical: bool) -> void:
	var lines: PackedInt32Array = xs if vertical else ys
	var steps: PackedInt32Array = ys if vertical else xs
	var width: int = xs.size() - 1
	for line: int in lines.size():
		# The side of the open run: -1 floor ends toward -axis, 1 toward +axis, 0 no run.
		var open_side: int = 0
		var start: int = 0
		for step: int in steps.size():
			var side: int = 0
			if step < steps.size() - 1:
				var before: bool = false
				var after: bool = false
				if line > 0:
					before = filled[(step * width + line - 1) if vertical else ((line - 1) * width + step)] != 0
				if line < lines.size() - 1:
					after = filled[(step * width + line) if vertical else (line * width + step)] != 0
				if before != after:
					side = 1 if before else -1
			if side == open_side:
				continue
			if open_side != 0:
				var run := EdgeRun.new()
				var at: float = lines[line] * _EPSILON
				var a: float = steps[start] * _EPSILON
				var b: float = steps[step] * _EPSILON
				run.from = Vector2(at, a) if vertical else Vector2(a, at)
				run.to = Vector2(at, b) if vertical else Vector2(b, at)
				run.outward = Vector2(open_side, 0) if vertical else Vector2(0, open_side)
				runs.append(run)
			open_side = side
			start = step


## The sorted, distinct millimetre coordinates of the rects' edges on [param axis] (0 = x, 1 = y), plus
## [param extra].
static func _lines(rects: Array[Rect2], axis: int, extra: Array[float]) -> PackedInt32Array:
	var seen: Dictionary[int, bool] = {}
	for value: float in extra:
		seen[_mm(value)] = true
	for rect: Rect2 in rects:
		seen[_mm(rect.position[axis])] = true
		seen[_mm(rect.end[axis])] = true
	var sorted: Array = seen.keys()
	sorted.sort()
	return PackedInt32Array(sorted)


## One byte per cell of the grid between the lines, row by row: 1 where a rect covers it.
static func _filled(rects: Array[Rect2], xs: PackedInt32Array, ys: PackedInt32Array) -> PackedByteArray:
	var width: int = xs.size() - 1
	var filled := PackedByteArray()
	filled.resize(width * (ys.size() - 1))
	for rect: Rect2 in rects:
		var x0: int = xs.bsearch(_mm(rect.position.x))
		var x1: int = xs.bsearch(_mm(rect.end.x))
		for y: int in range(ys.bsearch(_mm(rect.position.y)), ys.bsearch(_mm(rect.end.y))):
			for x: int in range(x0, x1):
				filled[y * width + x] = 1
	return filled


static func _mm(value: float) -> int:
	return roundi(value / _EPSILON)


## A 32-bit integer mix of the square, the seed and a salt (no Object hash: the same room on every platform).
static func _mix(cell: Vector2i, seed_value: int, salt: int) -> int:
	var h: int = (cell.x * 374761393 + cell.y * 668265263 + (seed_value & _MASK) * 1442695041
			+ (seed_value >> 32) * 1013904223 + salt * 1274126177) & _MASK
	h = ((h ^ (h >> 15)) * 0x2c1b3c6d) & _MASK
	h = ((h ^ (h >> 12)) * 0x297a2d39) & _MASK
	return h ^ (h >> 15)
