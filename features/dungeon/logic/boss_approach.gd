class_name BossApproach
extends RefCounted
## The way to the boss as plain numbers: the corridor and the round arena at its end ([BossPlaces] reads them from the
## section's markers). Points are world x/z. Node-free.

## The middle of the corridor's two ends: where she comes in, and where it opens into the arena.
var start: Vector2 = Vector2.ZERO
var end: Vector2 = Vector2.ZERO
var arena_centre: Vector2 = Vector2.ZERO
var arena_radius: float = 0.0
## Half the corridor's width.
var half_width: float = 3.0


## How far along the corridor [param at] is: 0 at its start and in the generated rooms before and beside it, 1 at its end
## and in the arena.
func progress(at: Vector2) -> float:
	var way: Vector2 = end - start
	if way.is_zero_approx() or not contains(at):
		return 0.0
	return clampf((at - start).dot(way) / way.length_squared(), 0.0, 1.0)


## True in the corridor and in the arena, false in the generated rooms before and beside them.
func contains(at: Vector2) -> bool:
	if at.distance_to(arena_centre) <= arena_radius:
		return true
	var way: Vector2 = end - start
	var along: float = (at - start).dot(way.normalized())
	return along >= 0.0 and along <= way.length() + 1.0 and absf((at - start).cross(way.normalized())) <= half_width
