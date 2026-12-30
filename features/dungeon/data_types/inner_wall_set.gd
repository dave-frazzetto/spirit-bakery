class_name InnerWallSet
extends Resource
## The drawings of one biome's low walls and giant columns, and how they are put together. The walls' boxes stay the
## collision (a column's is rounded); every drawing is a flat cut-out. Edit the `*_walls.tres` of
## `data/dungeon/scenery/`; a biome names its set.

@export_group("Low walls")
## Variants of a stretch of wall seen from the front, set side by side along x.
@export var low_walls: Array[SceneryArt] = []
## Narrow variants: one per half metre of a wall running along z, and on runs too short for the wide ones.
@export var low_walls_narrow: Array[SceneryArt] = []
## The right end of a long run (optional; never mirrored).
@export var low_wall_end: SceneryArt
## Metres two neighbouring pieces of a run overlap.
@export_range(0.0, 1.0, 0.01) var piece_overlap: float = 0.2
## Metres a run may reach past its wall's ends.
@export_range(0.0, 1.0, 0.01) var overhang: float = 0.2
## Metres a wall's foot stands before the middle of its box, towards the camera.
@export_range(-0.5, 0.5, 0.01) var wall_forward: float = 0.1
## A long wall is cut in stretches of about this many metres, each turning see-through by itself.
@export_range(0.5, 10.0, 0.5) var chunk_metres: float = 2.0
## The most a piece is moved sideways and in depth from its place, in metres, so a row is not even.
@export_range(0.0, 0.3, 0.01) var jitter_side: float = 0.0
@export_range(0.0, 0.3, 0.01) var jitter_depth: float = 0.0
## The most rows of pixels a piece is sunk into the floor, so the heights differ.
@export_range(0, 16) var sink_px: int = 0
## What the low walls' colours are multiplied by, and by how much less single pieces get (0.15 = down to 85 percent).
@export_range(0.3, 1.0, 0.01) var low_wall_brightness: float = 1.0
@export_range(0.0, 0.5, 0.01) var shade_jitter: float = 0.0

@export_group("Giant columns")
## A wall block at least this wide and this deep (metres) is a giant column.
@export_range(0.5, 5.0, 0.25) var pillar_min_side: float = 1.5
## A column block at least this wide (metres) takes the wide drawings.
@export_range(0.5, 5.0, 0.25) var wide_min_side: float = 2.0
@export var column_foot: SceneryArt
## Stacked upwards on the foot.
@export var column_shaft: SceneryArt
## Takes the place of one of the lower shafts of some columns (optional).
@export var column_shaft_knot: SceneryArt
@export_range(0.0, 1.0, 0.05) var knot_share: float = 0.5
## A second trunk just behind the first (optional).
@export var column_back: SceneryArt
@export var column_wide_foot: SceneryArt
@export var column_wide_shaft: SceneryArt
## Pixels the second trunk stands to the right of the first (wide columns: half as far again).
@export_range(-64, 64, 1) var back_offset_px: int = 9
## Metres a column is drawn before the middle of its box, towards the camera.
@export_range(-1.0, 1.0, 0.01) var column_forward: float = 0.2
## How high the columns rise, in metres: past the top of every view, so their end is never seen.
@export_range(4.0, 80.0, 1.0) var shaft_height: float = 30.0
## The shaft darkens one drawing at a time from this height to the next one, in metres.
@export_range(0.0, 30.0, 0.25) var dark_from: float = 4.0
@export_range(0.5, 40.0, 0.25) var dark_to: float = 14.0
## What the shaft's colours are multiplied by where it is darkest.
@export var dark_color: Color = Color(0.3, 0.26, 0.42)
## Share of the columns that are broken off low instead of giant, for a room that feels crowded (0 = none).
## Never one of the four round the shopkeeper.
@export_range(0.0, 1.0, 0.05) var short_share: float = 0.0
## Height of such a short column above its foot, in metres.
@export_range(1.0, 4.0, 0.5) var short_height: float = 2.0

@export_group("")
## When a wall or column turns see-through.
@export var see_through: SeeThroughSettings


## Every drawing of the set (a slot left empty is skipped).
func pieces() -> Array[SceneryArt]:
	var all: Array[SceneryArt] = []
	all.append_array(low_walls)
	all.append_array(low_walls_narrow)
	all.append_array([low_wall_end, column_foot, column_shaft, column_shaft_knot, column_back, column_wide_foot,
			column_wide_shaft])
	return all.filter(func(art: SceneryArt) -> bool: return art != null)


## True when nothing needed is missing, so rooms can be built with it.
func is_complete() -> bool:
	return not low_walls.is_empty() and not low_walls_narrow.is_empty() and column_foot != null and column_shaft != null \
			and column_wide_foot != null and column_wide_shaft != null and see_through != null
