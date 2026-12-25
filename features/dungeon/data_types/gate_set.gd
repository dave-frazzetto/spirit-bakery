@tool
class_name GateSet
extends Resource
## The drawings of a dungeon door, a freestanding gate: three views by the rim it stands on, each closed and open.

## A gate in the far (north) rim, seen from the front.
@export var front_closed: SceneryArt
@export var front_open: SceneryArt
## A gate in a side rim, drawn for the left one and mirrored on the right.
@export var side_closed: SceneryArt
@export var side_open: SceneryArt
## A gate in the near (south) rim: low, so it never hides the floor behind it.
@export var low_closed: SceneryArt
@export var low_open: SceneryArt
## Metres toward the camera (+z) from the door's middle where the side drawing's foot stands: the near end of the
## opening.
@export_range(0.0, 3.0, 0.05) var side_foot_offset: float = 1.5


## The drawing of [param view] (a [enum GateSide.View]), open or closed.
func art(view: int, open: bool) -> SceneryArt:
	match view:
		GateSide.View.SIDE:
			return side_open if open else side_closed
		GateSide.View.LOW:
			return low_open if open else low_closed
		_:
			return front_open if open else front_closed
