@tool
class_name GateSide
extends RefCounted
## Which of the three gate drawings a door wears, from the way it faces (node-free). The camera always looks north, so
## a door facing south is seen from the front, one in an east or west wall from the side, and one facing north from
## behind, where only a low gate fits.

## FRONT: the far (north) rim. SIDE: the left and right rims. LOW: the near (south) rim.
enum View {FRONT, SIDE, LOW}


## The view of a door facing [param facing] (its local +z in the world): the dominant horizontal axis decides.
static func view_of(facing: Vector3) -> View:
	if absf(facing.x) > absf(facing.z):
		return View.SIDE
	return View.FRONT if facing.z >= 0.0 else View.LOW


## True for a door in the right (east) rim: the side drawing is drawn for the left rim and is mirrored there.
static func is_mirrored(facing: Vector3) -> bool:
	return view_of(facing) == View.SIDE and facing.x < 0.0
