class_name EdgeFogPlan
extends RefCounted
## Node-free rule of the dungeon's edge fog: which walls stand at the floor's edge and how far the fog over each
## reaches. Fog only spreads over floor, never out over the pit. A wall with floor on every side is an inner wall:
## it gets no fog and stays drawn. A wall on the far side (towards -y) has the room's fog; one on the near side or at
## the left or right is open: [FloorEdge] hangs there, and the fog is thin or none. Rects are in world x/z (Rect2 y = world z).

## How far past a wall's side the floor is looked for, in metres.
const PROBE := 0.25
const SIDES: Array[Vector2] = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]


## The fog over one wall at the edge.
class Patch:
	extends RefCounted
	## The wall itself: fully dark.
	var core: Rect2
	## What the fog covers: the wall grown over the floor next to it.
	var cover: Rect2
	## On the near side or at the left or right of the floor, not on the far side.
	var open: bool = false


class Plan:
	extends RefCounted
	var patches: Array[Patch] = []
	## Indices into the walls given: the inner ones.
	var inner: PackedInt32Array = PackedInt32Array()


## The fog reaches [param reach] metres from a far wall and [param open_reach] from an open one (below 0: the same).
static func plan(walls: Array[Rect2], floors: Array[Rect2], reach: float, open_reach: float = -1.0) -> Plan:
	var result := Plan.new()
	for i: int in walls.size():
		var wall: Rect2 = walls[i]
		var open: bool = _is_open(wall, floors)
		var spread: float = open_reach if open and open_reach >= 0.0 else reach
		var cover: Rect2 = wall
		var at_edge: bool = false
		for side: Vector2 in SIDES:
			var beyond: Vector2 = wall.get_center() + side * (wall.size * 0.5 + Vector2.ONE * PROBE)
			if _on_floor(beyond, floors):
				cover = cover.expand(wall.get_center() + side * (wall.size * 0.5 + Vector2.ONE * spread))
			else:
				at_edge = true
		if not at_edge:
			result.inner.append(i)
			continue
		var patch := Patch.new()
		patch.core = wall
		patch.open = open
		# Along the edge the fog runs on past the wall's ends, so neighbouring walls join without a seam.
		patch.cover = cover
		result.patches.append(patch)
	return result


## Which side of the floor the wall is on, from its long side: one along x is far when nothing lies north of it, one
## along z (a side wall, also where it ends at a far corner) when floor lies left and right of it and nothing north.
static func _is_open(wall: Rect2, floors: Array[Rect2]) -> bool:
	var centre: Vector2 = wall.get_center()
	var half: Vector2 = wall.size * 0.5 + Vector2.ONE * PROBE
	if wall.size.y > wall.size.x and not (_on_floor(centre + Vector2.LEFT * half.x, floors)
			and _on_floor(centre + Vector2.RIGHT * half.x, floors)):
		return true
	return _on_floor(centre + Vector2.UP * half.y, floors)


static func _on_floor(at: Vector2, floors: Array[Rect2]) -> bool:
	for rect: Rect2 in floors:
		if rect.has_point(at):
			return true
	return false
