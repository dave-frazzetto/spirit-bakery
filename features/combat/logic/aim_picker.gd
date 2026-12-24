class_name AimPicker
extends RefCounted
## Which enemy a dragged aiming card points at (Trello "nearest-enemy aim", ADR
## `aiming-picks-the-nearest-enemy-with-stickiness-and-a-thumb-offset-on-touch`): the candidate whose aim point is
## nearest the pointer, anywhere on the battlefield, so there are no gaps between enemies and no overlap where the
## front one always wins. Sticky: once one is picked, another takes over only when it is clearly nearer (at least
## [param stickiness] of the current distance nearer), so the aim does not flicker between two close enemies.
## Node-free: the scene passes screen points (global pixels) of the aimable enemies; an infinite point is no
## candidate (a dead or unaimable enemy, or one with no point on screen).


## The index in [param points] of the candidate nearest [param pointer]; -1 when none is finite. [param current]
## is the index picked before (-1 = none): it stays unless the nearest one is at least [param stickiness] (0..1)
## nearer than it. A tap passes no current (-1) and no stickiness.
static func pick(pointer: Vector2, points: Array[Vector2], current: int = -1, stickiness: float = 0.0) -> int:
	var best: int = -1
	var best_dist: float = INF
	for i: int in points.size():
		if not points[i].is_finite():
			continue
		var dist: float = pointer.distance_to(points[i])
		if dist < best_dist:
			best = i
			best_dist = dist
	if best < 0 or current < 0 or current >= points.size() or current == best or not points[current].is_finite():
		return best
	var current_dist: float = pointer.distance_to(points[current])
	return best if best_dist <= current_dist * (1.0 - clampf(stickiness, 0.0, 1.0)) else current


## Where a finger's aim is measured from on touch: [param offset] pixels above [param finger], so the thumb does
## not cover the enemy it aims at.
static func thumb_point(finger: Vector2, offset: float) -> Vector2:
	return finger + Vector2(0.0, -offset)
