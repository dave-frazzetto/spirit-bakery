class_name FootPush
extends RefCounted
## Moves somebody who ended up inside a small collision box (a prop's foot, a walk-in find's) out of it. Fights pay those
## boxes no heed, so whoever stood in one when the fight ended has to be freed. Node-free, ground plane (x, z).

const STEP := 0.05
const REACH := 4.0
const ANGLES := 32


## The nearest place to [param at] that is [param radius] metres clear of [param boxes] and [param solids] and on one of
## [param floors]. [param at] itself when it is in none of [param boxes], or when there is no such place near.
static func out(at: Vector2, radius: float, boxes: Array[Rect2], solids: Array[Rect2], floors: Array[Rect2]) -> Vector2:
	if not _inside(at, radius, boxes):
		return at
	for ring: int in range(1, int(REACH / STEP) + 1):
		for i: int in ANGLES:
			var point: Vector2 = at + Vector2.from_angle(TAU * i / ANGLES) * STEP * ring
			if not _inside(point, radius, boxes) and not _inside(point, radius, solids) \
					and floors.any(func(ground: Rect2) -> bool: return ground.has_point(point)):
				return point
	return at


static func _inside(point: Vector2, radius: float, rects: Array[Rect2]) -> bool:
	return rects.any(func(rect: Rect2) -> bool: return rect.grow(radius).has_point(point))
