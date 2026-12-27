class_name InnerWallPlan
extends RefCounted
## Node-free plan of what stands on the walls inside a room (floor on every side, see [EdgeFogPlan]): the big square
## blocks become giant pillars, everything else is laid out in squares of [constant CELL] metres so the drawn pieces
## repeat, end and turn by looking at the neighbouring squares. Touching walls (back-to-back pairs, corners) join into
## one [Group] with no seam between them. Rects are in world x/z (Rect2 y = world z).

## Side of a wall square, in metres (16 pixels). Every wall of the sections is a whole number of them.
const CELL := 0.5
const STEPS: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]


## Walls that touch each other.
class Group:
	extends RefCounted
	## Footprint of each wall in the group.
	var walls: Array[Rect2] = []
	## Every square it covers, from the far side to the near one (painter's order).
	var cells: Array[Vector2i] = []


var groups: Array[Group] = []
## Footprints of the giant pillars.
var pillars: Array[Rect2] = []


## [param pillar_min_side]: a block at least this wide and this deep (metres) is a pillar.
static func plan(walls: Array[Rect2], pillar_min_side: float) -> InnerWallPlan:
	var result := InnerWallPlan.new()
	var owner_of: Dictionary[Vector2i, int] = {}
	var low: Array[Rect2] = []
	for wall: Rect2 in walls:
		if minf(wall.size.x, wall.size.y) >= pillar_min_side - 0.001:
			result.pillars.append(wall)
			continue
		for cell: Vector2i in cells_of(wall):
			owner_of[cell] = low.size()
		low.append(wall)
	var seen: Dictionary[Vector2i, bool] = {}
	for start: Vector2i in owner_of:
		if seen.has(start):
			continue
		var group := Group.new()
		var members: Dictionary[int, bool] = {}
		var open: Array[Vector2i] = [start]
		seen[start] = true
		while not open.is_empty():
			var cell: Vector2i = open.pop_back()
			group.cells.append(cell)
			members[owner_of[cell]] = true
			for step: Vector2i in STEPS:
				if owner_of.has(cell + step) and not seen.has(cell + step):
					seen[cell + step] = true
					open.append(cell + step)
		group.cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
		for index: int in members:
			group.walls.append(low[index])
		result.groups.append(group)
	return result


## The squares [param wall] covers (at least one each way); a wall off the grid takes the nearest ones.
static func cells_of(wall: Rect2) -> Array[Vector2i]:
	var from := Vector2i((wall.position / CELL).round())
	var count: Vector2i = Vector2i((wall.size / CELL).round()).maxi(1)
	var cells: Array[Vector2i] = []
	for z: int in count.y:
		for x: int in count.x:
			cells.append(from + Vector2i(x, z))
	return cells
