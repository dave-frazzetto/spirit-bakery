@tool
class_name SectionSocket
extends Marker3D
## An opening of a [RoomSection] where another section can join. Put it on the section's boundary, at the middle of the
## gap in its wall; the generator joins two sections by putting a socket on top of one that faces the other way and has
## the same width. Unused sockets are plugged with a wall.

enum Facing { NORTH, EAST, SOUTH, WEST }

## Widths sockets may have (metres); two sockets only join when equal.
const WIDTHS: Array[int] = [4, 6, 8]

## The way out of the section: north is -z, east is +x.
@export var facing: Facing = Facing.EAST
@export_range(4, 8, 2) var width: int = 6
