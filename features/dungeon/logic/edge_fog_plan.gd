class_name EdgeFogPlan
extends RefCounted
## Node-free rule of the dungeon's edge fog: which walls stand at the floor's edge and how far the fog over each
## reaches. Fog only spreads over floor, never out over the pit. A wall with floor on every side is an inner wall:
## it gets no fog and stays drawn. Rects are in world x/z (Rect2 y = world z).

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


class Plan:
	extends RefCounted
	var patches: Array[Patch] = []
	## Indices into the walls given: the inner ones.
	var inner: PackedInt32Array = PackedInt32Array()


static func plan(walls: Array[Rect2], floors: Array[Rect2], reach: float) -> Plan:
	var result := Plan.new()
	for i: int in walls.size():
		var wall: Rect2 = walls[i]
		var cover: Rect2 = wall
		var at_edge: bool = false
		for side: Vector2 in SIDES:
			var beyond: Vector2 = wall.get_center() + side * (wall.size * 0.5 + Vector2.ONE * PROBE)
			if _on_floor(beyond, floors):
				cover = cover.expand(wall.get_center() + side * (wall.size * 0.5 + Vector2.ONE * reach))
			else:
				at_edge = true
		if not at_edge:
			result.inner.append(i)
			continue
		var patch := Patch.new()
		patch.core = wall
		# Along the edge the fog runs on past the wall's ends, so neighbouring walls join without a seam.
		patch.cover = cover
		result.patches.append(patch)
	return result


static func _on_floor(at: Vector2, floors: Array[Rect2]) -> bool:
	for rect: Rect2 in floors:
		if rect.has_point(at):
			return true
	return false
