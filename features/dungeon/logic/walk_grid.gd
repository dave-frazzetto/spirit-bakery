class_name WalkGrid
extends RefCounted
## A coarse picture of where the witch can walk: ground rectangles minus walls (grown by her radius), on a grid of
## [constant CELL] metres. Node-free; the generator uses it to prove a room's doors, feature and gathering spots can be
## reached from the spawn, and [SectionLint] to prove a section's sockets are joined inside it.

const CELL := 0.5
## Metres the witch needs on each side of a wall.
const AGENT_RADIUS := 0.5

var _origin: Vector2 = Vector2.ZERO
var _w: int = 0
var _h: int = 0
var _floor: PackedByteArray = PackedByteArray()
## Cells blocked by a wall grown by the witch's radius.
var _blocked: PackedByteArray = PackedByteArray()
## Cells covered by a wall as drawn (not grown): what a fight actor cannot stand on.
var _solid: PackedByteArray = PackedByteArray()
var _seen: PackedByteArray = PackedByteArray()


## [param floors]: walkable ground; [param walls]: boxes the witch cannot cross.
func _init(floors: Array[Rect2], walls: Array[Rect2]) -> void:
	if floors.is_empty():
		return
	var low: Vector2 = floors[0].position
	var high: Vector2 = floors[0].end
	for rect: Rect2 in floors:
		low = Vector2(minf(low.x, rect.position.x), minf(low.y, rect.position.y))
		high = Vector2(maxf(high.x, rect.end.x), maxf(high.y, rect.end.y))
	_origin = low - Vector2(2, 2)
	_w = int(ceil((high.x - low.x + 4.0) / CELL))
	_h = int(ceil((high.y - low.y + 4.0) / CELL))
	_floor.resize(_w * _h)
	_blocked.resize(_w * _h)
	_solid.resize(_w * _h)
	for rect: Rect2 in floors:
		_paint(_floor, rect, 1)
	for rect: Rect2 in walls:
		_paint(_solid, rect, 1)
		_paint(_blocked, rect.grow(AGENT_RADIUS), 1)


func is_empty() -> bool:
	return _w == 0


## True where the witch could stand: on the ground and clear of every wall.
func is_free(point: Vector2) -> bool:
	var i: int = _index(point)
	return i >= 0 and _floor[i] == 1 and _blocked[i] == 0


## Floods the walkable cells reachable from [param start] (the nearest free cell within 1.5 m when it is not free).
## Returns false when there is none.
func flood(start: Vector2) -> bool:
	_seen = PackedByteArray()
	_seen.resize(_w * _h)
	var first: int = _nearest_free(start, 1.5)
	if first < 0:
		return false
	var queue: PackedInt32Array = PackedInt32Array([first])
	_seen[first] = 1
	var head: int = 0
	while head < queue.size():
		var i: int = queue[head]
		head += 1
		var x: int = i % _w
		var y: int = i / _w
		for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = x + step.x
			var ny: int = y + step.y
			if nx < 0 or ny < 0 or nx >= _w or ny >= _h:
				continue
			var j: int = ny * _w + nx
			if _seen[j] == 0 and _floor[j] == 1 and _blocked[j] == 0:
				_seen[j] = 1
				queue.append(j)
	return true


## True when the last [method flood] reached a cell within [param radius] metres of [param point].
func reached(point: Vector2, radius: float) -> bool:
	if _seen.is_empty():
		return false
	var cells: int = int(ceil(radius / CELL))
	var centre: Vector2i = _cell(point)
	for dy: int in range(-cells, cells + 1):
		for dx: int in range(-cells, cells + 1):
			var x: int = centre.x + dx
			var y: int = centre.y + dy
			if x < 0 or y < 0 or x >= _w or y >= _h:
				continue
			if Vector2(dx, dy).length() * CELL <= radius and _seen[y * _w + x] == 1:
				return true
	return false


## The biggest patch of ground (in cells) that [param before] had reached and that is still free here, but that the last
## [method flood] did not reach: what new walls cut off. Both grids cover the same ground.
func largest_cut_off(before: WalkGrid) -> int:
	var lost := PackedByteArray()
	lost.resize(_w * _h)
	for i: int in lost.size():
		lost[i] = 1 if before._seen[i] == 1 and _blocked[i] == 0 and _seen[i] == 0 else 0
	var largest: int = 0
	var first: int = lost.find(1)
	while first >= 0:
		var queue := PackedInt32Array([first])
		lost[first] = 0
		var head: int = 0
		while head < queue.size():
			var i: int = queue[head]
			head += 1
			# The ground never touches the grid's rim, so a cell's neighbours are always inside.
			for j: int in [i - 1, i + 1, i - _w, i + _w]:
				if lost[j] == 1:
					lost[j] = 0
					queue.append(j)
		largest = maxi(largest, queue.size())
		first = lost.find(1, first)
	return largest


## The share (0..1) of the disc of [param radius] around [param point] that is ground without a wall on it.
func open_ratio(point: Vector2, radius: float) -> float:
	var cells: int = int(ceil(radius / CELL))
	var centre: Vector2i = _cell(point)
	var total: int = 0
	var open: int = 0
	for dy: int in range(-cells, cells + 1):
		for dx: int in range(-cells, cells + 1):
			if Vector2(dx, dy).length() * CELL > radius:
				continue
			total += 1
			var x: int = centre.x + dx
			var y: int = centre.y + dy
			if x < 0 or y < 0 or x >= _w or y >= _h:
				continue
			var i: int = y * _w + x
			if _floor[i] == 1 and _solid[i] == 0:
				open += 1
	return float(open) / float(maxi(total, 1))


## True when the cell of [param point] is ground without a wall on it (not grown by the witch's radius).
func is_open_ground(point: Vector2) -> bool:
	var i: int = _index(point)
	return i >= 0 and _floor[i] == 1 and _solid[i] == 0


func is_ground(point: Vector2) -> bool:
	var i: int = _index(point)
	return i >= 0 and _floor[i] == 1


func _paint(layer: PackedByteArray, rect: Rect2, value: int) -> void:
	var low: Vector2i = _cell(rect.position + Vector2(0.01, 0.01))
	var high: Vector2i = _cell(rect.end - Vector2(0.01, 0.01))
	for y: int in range(maxi(low.y, 0), mini(high.y, _h - 1) + 1):
		for x: int in range(maxi(low.x, 0), mini(high.x, _w - 1) + 1):
			layer[y * _w + x] = value


func _cell(point: Vector2) -> Vector2i:
	var local: Vector2 = (point - _origin) / CELL
	return Vector2i(floori(local.x), floori(local.y))


func _index(point: Vector2) -> int:
	var c: Vector2i = _cell(point)
	if c.x < 0 or c.y < 0 or c.x >= _w or c.y >= _h:
		return -1
	return c.y * _w + c.x


func _nearest_free(point: Vector2, radius: float) -> int:
	var cells: int = int(ceil(radius / CELL))
	var centre: Vector2i = _cell(point)
	var best: int = -1
	var best_d: float = INF
	for dy: int in range(-cells, cells + 1):
		for dx: int in range(-cells, cells + 1):
			var x: int = centre.x + dx
			var y: int = centre.y + dy
			if x < 0 or y < 0 or x >= _w or y >= _h:
				continue
			var i: int = y * _w + x
			var d: float = Vector2(dx, dy).length()
			if _floor[i] == 1 and _blocked[i] == 0 and d < best_d and d * CELL <= radius:
				best = i
				best_d = d
	return best
