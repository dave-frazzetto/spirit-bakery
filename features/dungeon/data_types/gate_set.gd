@tool
class_name GateSet
extends Resource
## The drawings of a dungeon door, a freestanding gate in the far (north) wall seen from the front. One per biome
## (`data/dungeon/scenery/gates/`).

@export var front_closed: SceneryArt
@export var front_open: SceneryArt
## The glow round the open gate. Empty = none.
@export var open_glow: GlowLook
## Pixels the open drawing is moved right of the door's middle, for one whose opening is left of its own middle (a
## boulder rolled aside), so the opening stays where it was.
@export_range(-64, 64) var open_shift_px: int = 0
## The dark plate behind the next room's icon, which sits in the opening.
@export var icon_backing: Color = Color.BLACK
