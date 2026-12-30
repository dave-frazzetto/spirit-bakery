class_name InnerWallPlan
extends RefCounted
## Node-free plan of the drawn walls of a room: the big square blocks become giant columns, every other wall inside the
## room is turned into runs along x (seen from the front) and single squares along z, and the walls on the far edge of the
## floor get a run too. Two walls back to back (two joined sections) are one row, never two. Rects are in world x/z
## (Rect2 y = world z, so the far side is -y).

## Side of a wall square, in metres (16 pixels). Every wall of the sections is a whole number of them.
const CELL := 0.5
## How far past a wall's far side the floor is looked for, in metres.
const PROBE := 0.25
## A column this near to the shopkeeper is one of the four round him (their corner is about 3.7 m away), in metres.
const SQUARE_REACH := 4.5


## A straight stretch of wall along x: its ends, and the z of its middle line.
class Run:
	extends RefCounted
	var from: float
	var to: float
	var z: float

	static func make(p_from: float, p_to: float, p_z: float) -> Run:
		var run := Run.new()
		run.from = p_from
		run.to = p_to
		run.z = p_z
		return run


## One drawing of a run: where its middle stands on x, which list it is from and which of that list.
class Placed:
	extends RefCounted
	enum Kind { WIDE, NARROW, END }
	var x: float
	var kind: Kind
	var index: int

	static func make(p_x: float, p_kind: Kind, p_index: int) -> Placed:
		var placed := Placed.new()
		placed.x = p_x
		placed.kind = p_kind
		placed.index = p_index
		return placed


## Runs inside the room, far to near.
var runs: Array[Run] = []
## Where a narrow piece stands for each square of a wall along z (centre, world x/z), far to near.
var posts: Array[Vector2] = []
## Runs on the far edge of the floor.
var far_runs: Array[Run] = []
## Footprints of the giant columns.
var pillars: Array[Rect2] = []


## [param walls]: the walls with floor on every side. [param far]: the walls on the far edge ([method far_walls]).
## [param pillar_min_side]: a block at least this wide and this deep (metres) is a column.
static func plan(walls: Array[Rect2], pillar_min_side: float, far: Array[Rect2] = []) -> InnerWallPlan:
	var result := InnerWallPlan.new()
	var low: Array[Rect2] = []
	var all: Dictionary[Vector2i, bool] = {}
	for wall: Rect2 in walls:
		if _is_pillar(wall, pillar_min_side):
			result.pillars.append(wall)
			continue
		low.append(wall)
		for cell: Vector2i in cells_of(wall):
			all[cell] = true
	var across: Dictionary[Vector2i, bool] = {}
	var along: Dictionary[Vector2i, bool] = {}
	for wall: Rect2 in low:
		var cells: Array[Vector2i] = cells_of(wall)
		var deep: bool = wall.size.y > wall.size.x + 0.01
		# A single square goes by what it touches.
		if is_equal_approx(wall.size.x, wall.size.y):
			var first: Vector2i = cells[0]
			var last: Vector2i = cells[-1]
			deep = (all.has(first + Vector2i.UP) or all.has(last + Vector2i.DOWN)) \
					and not (all.has(first + Vector2i.LEFT) or all.has(last + Vector2i.RIGHT))
		for cell: Vector2i in cells:
			(along if deep else across)[cell] = true
	result.runs = _runs(across)
	# A corner belongs to the run along x; of two columns side by side only one is drawn, between them.
	var columns: Array[Vector2i] = []
	for cell: Vector2i in along:
		if not across.has(cell):
			columns.append(cell)
	columns.sort_custom(_far_first)
	var taken: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in columns:
		if taken.has(cell):
			continue
		var x: float = (cell.x + 0.5) * CELL
		var beside: Vector2i = cell + Vector2i.RIGHT
		if along.has(beside) and not across.has(beside):
			taken[beside] = true
			x += CELL * 0.5
		result.posts.append(Vector2(x, (cell.y + 0.5) * CELL))
	var far_cells: Dictionary[Vector2i, bool] = {}
	for wall: Rect2 in far:
		if not _is_pillar(wall, pillar_min_side):
			for cell: Vector2i in cells_of(wall):
				far_cells[cell] = true
	result.far_runs = _runs(far_cells)
	return result


## Of [param walls] those on the far edge of the floor: not inner ([param inner] indices), at least as wide as deep, and
## with no floor beyond them.
static func far_walls(walls: Array[Rect2], inner: PackedInt32Array, floors: Array[Rect2]) -> Array[Rect2]:
	var far: Array[Rect2] = []
	for i: int in walls.size():
		var wall: Rect2 = walls[i]
		if inner.has(i) or wall.size.x < wall.size.y - 0.01:
			continue
		var beyond := Vector2(wall.get_center().x, wall.position.y - PROBE)
		if not floors.any(func(floor_rect: Rect2) -> bool: return floor_rect.has_point(beyond)):
			far.append(wall)
	return far


## The drawings of a run from [param from] to [param to] (metres): wide pieces of [param widths] side by side,
## overlapping by [param overlap], the last one an end drawing ([param end_width], 0 = none) on a long run; a run too short
## for them takes narrow pieces. Nothing reaches more than [param overhang] past the run, except a narrow piece wider
## than the wall itself.
static func fill(from: float, to: float, widths: PackedFloat32Array, narrow: PackedFloat32Array, end_width: float,
		overlap: float, overhang: float, seed_value: int) -> Array[Placed]:
	var placed: Array[Placed] = []
	var lo: float = from - overhang
	var hi: float = to + overhang
	var smallest: float = INF
	for width: float in widths:
		smallest = minf(smallest, width)
	if hi - lo < smallest:
		if narrow.is_empty():
			return placed
		var width: float = narrow[0]
		var count: int = maxi(1, ceili((to - from) / maxf(width - overlap, 0.1) - 0.25))
		for i: int in count:
			var middle: float = from + (to - from) * (float(i) + 0.5) / float(count)
			var index: int = posmod(hash([seed_value, i, roundi(from * 100.0)]), narrow.size())
			var half: float = narrow[index] * 0.5
			if count > 1:
				middle = clampf(middle, lo + half, maxf(lo + half, hi - half))
			placed.append(Placed.make(middle, Placed.Kind.NARROW, index))
		return placed
	var x: float = lo
	var previous: int = -1
	while x < hi - overlap - 0.001:
		var index: int = posmod(hash([seed_value, placed.size(), roundi(from * 100.0)]), widths.size())
		if index == previous:
			index = (index + 1) % widths.size()
		var kind: Placed.Kind = Placed.Kind.WIDE
		var width: float = widths[index]
		if x + width >= hi:
			if end_width > 0.0 and placed.size() >= 2:
				kind = Placed.Kind.END
				width = end_width
				index = 0
			# A narrower last piece may stop short: then another one follows.
			if x + width >= hi:
				placed.append(Placed.make(hi - width * 0.5, kind, index))
				break
		placed.append(Placed.make(x + width * 0.5, kind, index))
		previous = index
		x += maxf(width - overlap, 0.1)
	return placed


## The squares [param wall] covers (at least one each way); a wall off the grid takes the nearest ones.
static func cells_of(wall: Rect2) -> Array[Vector2i]:
	var from := Vector2i((wall.position / CELL).round())
	var count: Vector2i = Vector2i((wall.size / CELL).round()).maxi(1)
	var cells: Array[Vector2i] = []
	for z: int in count.y:
		for x: int in count.x:
			cells.append(from + Vector2i(x, z))
	return cells


## True for a column that is never broken off low: one of the four round a thing at [param tall_round] (world x/z).
static func stays_tall(column: Rect2, tall_round: Array[Vector2]) -> bool:
	return tall_round.any(func(at: Vector2) -> bool: return column.get_center().distance_to(at) <= SQUARE_REACH)


static func _is_pillar(wall: Rect2, pillar_min_side: float) -> bool:
	return minf(wall.size.x, wall.size.y) >= pillar_min_side - 0.001


## The rows of [param cells] as runs, far to near. A square with another right in front of it is left out, so walls back
## to back make one run.
static func _runs(cells: Dictionary[Vector2i, bool]) -> Array[Run]:
	var shown: Array[Vector2i] = []
	for cell: Vector2i in cells:
		if not cells.has(cell + Vector2i.DOWN):
			shown.append(cell)
	shown.sort_custom(_far_first)
	var result: Array[Run] = []
	var last := Vector2i.ZERO
	for cell: Vector2i in shown:
		if not result.is_empty() and cell == last + Vector2i.RIGHT:
			result[-1].to += CELL
		else:
			result.append(Run.make(cell.x * CELL, (cell.x + 1) * CELL, (cell.y + 0.5) * CELL))
		last = cell
	return result


static func _far_first(a: Vector2i, b: Vector2i) -> bool:
	return a.y < b.y or (a.y == b.y and a.x < b.x)
