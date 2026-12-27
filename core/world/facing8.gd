class_name Facing8
extends RefCounted
## Node-free facing rules of a character drawn in eight directions (ADR
## `the-witch-is-drawn-in-all-eight-directions-and-never-mirrored`). Vectors are on the ground plane (x, z) as
## [Vector2]; the camera never yaws, so +x is screen right and +y (world +z) is toward the camera, the front. Every
## direction has its own drawing, lit from the top left: nothing is ever mirrored.

## Clockwise on screen from the front, one step is 45 degrees.
enum Dir { FRONT, FRONT_RIGHT, RIGHT, BACK_RIGHT, BACK, BACK_LEFT, LEFT, FRONT_LEFT }

## The name of each [enum Dir]'s own drawing (the plain side ones face screen right).
const DRAWN: Array[StringName] = [&"front", &"front_side", &"side", &"back_side", &"back", &"back_side_left",
		&"side_left", &"front_side_left"]
const ANIM_IDLE := &"idle"
const ANIM_WALK := &"walk"

const STEP_DEGREES := 45.0


## The direction nearest to [param vector]; [param current] for a zero vector. [param stickiness_degrees] widens the
## [param current] direction's own sector on both sides, so a stick held near a border does not flicker.
static func from_vector(vector: Vector2, current: Dir, stickiness_degrees: float = 0.0) -> Dir:
	if vector.is_zero_approx():
		return current
	var degrees: float = rad_to_deg(atan2(vector.x, vector.y))
	var off: float = absf(wrapf(degrees - int(current) * STEP_DEGREES, -180.0, 180.0))
	if off <= STEP_DEGREES * 0.5 + stickiness_degrees:
		return current
	return posmod(roundi(degrees / STEP_DEGREES), Dir.size()) as Dir


## True when [param next] is one of the two straight directions beside the diagonal [param current]: what two keys let
## go a few frames apart look like, so the owner waits a moment before turning to it.
static func is_diagonal_release(current: Dir, next: Dir) -> bool:
	var apart: int = posmod(int(next) - int(current), Dir.size())
	return int(current) % 2 == 1 and (apart == 1 or apart == Dir.size() - 1)


static func drawn_name(direction: Dir) -> StringName:
	return DRAWN[direction]


## The animation "<anim>_<drawn direction>" that shows [param direction].
static func animation_name(anim: StringName, direction: Dir) -> StringName:
	return StringName("%s_%s" % [anim, drawn_name(direction)])
