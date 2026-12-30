class_name FlyoverPlan
extends RefCounted
## When a huge creature flies past, and where ([BiomeAir] shows it). Node-free. The time between two of them is random,
## [member average] seconds in the long run; it goes on from room to room and stands still in fights, so none ever starts
## in one.

## A gap of air must be this wide, in metres, to be flown through.
const GAP_WIDTH := 3.0
## How near the witch the platform's edge must be for the air beyond it to be on the screen: towards the camera, away from it.
const REACH_NEAR := 2.5
const REACH_FAR := 6.0
## Where a creature flies then: metres beyond the edge (never under the floor: the cliff there is drawn in the fog's colour
## and hides what is behind it), and its height, so it shows below the band of ground at the near edge and over a low wall
## at the far one.
const NEAR_LANE := Vector2(0.4, -3.0)
const FAR_LANE := Vector2(6.0, -2.0)

## Seconds between two creatures in the long run; 0 = none ever.
var average: float = 0.0
## How far a gap may be from the average, as a share of it: 0.6 = from 40% to 160%.
var spread: float = 0.6

var _rng: RandomNumberGenerator
var _left: float = -1.0


func _init(rng: RandomNumberGenerator) -> void:
	_rng = rng


## Lets [param delta] seconds pass; true when the next creature sets off now. While one is [param flying] the next waits
## for it to be gone.
func tick(delta: float, fighting: bool, flying: bool) -> bool:
	if average <= 0.0 or fighting:
		return false
	if _left < 0.0:
		_left = next_gap()
	_left = maxf(_left - delta, 0.0)
	if _left > 0.0 or flying:
		return false
	_left = next_gap()
	return true


func next_gap() -> float:
	return average * _rng.randf_range(1.0 - spread, 1.0 + spread)


## The open air nearest to [param at] that shows on the screen, beside the platform's edge towards or away from the camera:
## x the height, y the world z to fly at. [constant Vector2.INF] when the platform fills the view.
static func open_lane(floors: Array[Rect2], at: Vector2) -> Vector2:
	var best := Vector2.INF
	var nearest: float = 1.0
	for rect: Rect2 in floors:
		for side: float in [1.0, -1.0]:
			var edge: float = rect.end.y if side > 0.0 else rect.position.y
			var away: float = (edge - at.y) * side / (REACH_NEAR if side > 0.0 else REACH_FAR)
			if at.x < rect.position.x or at.x > rect.end.x or away < 0.0 or away >= nearest:
				continue
			var gap := Rect2(at.x - 0.5, edge + 0.05 if side > 0.0 else edge - GAP_WIDTH, 1.0, GAP_WIDTH - 0.05)
			if floors.any(func(other: Rect2) -> bool: return other.intersects(gap)):
				continue
			nearest = away
			var lane: Vector2 = NEAR_LANE if side > 0.0 else FAR_LANE
			best = Vector2(lane.y, edge + lane.x * side)
	return best
