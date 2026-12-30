@tool
class_name FloorTileSet
extends Resource
## The drawn floor of one biome: 1 m squares of 32x32 pixels in groups (grey stone, cold stone, warm earth, moss), what
## lies over them in patches and the light shafts across them, all unlit and drawn as one ([FloorDressing]). Every piece
## is a [SceneryArt]; with no drawing at all the floor keeps its flagstone shader.

## The kinds of ground. A room takes one group from its seed, and from it [member tiles_per_room] tiles that it
## uses for its whole floor, one picked per square.
@export var groups: Array[FloorTileGroup] = []
## How many tiles of its group a room uses (fewer when the group has fewer drawn).
@export_range(1, 16) var tiles_per_room: int = 3
## Small drawings laid over single squares (cracks, a moss tuft), transparent around. Never two side by side.
@export var overlays: Array[SceneryArt] = []
## Share of the floor squares that may get an overlay.
@export_range(0.0, 1.0, 0.01) var overlay_chance: float = 0.08

@export_group("Patches")
## A second ground lying in large hard-edged patches over the first (pale blue stone, light moss): 1 m tiles.
@export var patch_a: Array[SceneryArt] = []
## A third one, over the second (bare soil).
@export var patch_b: Array[SceneryArt] = []
## Share of the floor each kind of patch covers, about (their shapes overlap and run off the edges).
@export_range(0.0, 1.0, 0.01) var patch_a_coverage: float = 0.3
@export_range(0.0, 1.0, 0.01) var patch_b_coverage: float = 0.1
## The smallest and largest half width of a patch, in metres.
@export var patch_radius: Vector2 = Vector2(1.0, 3.0)
## How ragged the patch borders are (0 = smooth ellipses).
@export_range(0.0, 1.0, 0.05) var patch_ragged: float = 0.45

@export_group("Light shafts")
## Slanting see-through bands of light on the floor: the middle tile and the two borders (empty: none).
@export var shaft: SceneryArt
@export var shaft_edge_left: SceneryArt
@export var shaft_edge_right: SceneryArt
## Metres from one band to the next, measured along the x axis.
@export_range(2.0, 30.0, 0.5) var shaft_spacing: float = 7.0
## Width of a band in tiles.
@export_range(2, 8) var shaft_width: int = 2
## How far a band moves towards -x for each metre it runs towards the camera (0 = straight down the screen). Below 0 it
## comes from the top left, as all light does.
@export_range(-2.0, 2.0, 0.05) var shaft_slant: float = -0.7
## Share of the bands that are lit.
@export_range(0.0, 1.0, 0.05) var shaft_share: float = 0.8

@export_group("Parasite")
## Of the squares the biome would infect ([InfectionPick]), the share that shows it on the floor.
@export_range(0.0, 1.0, 0.01) var infection_share: float = 0.2

@export_group("Floor edge")
## What hangs below the floor where it ends at the drop ([FloorEdge]), 32 pixels wide: on the near side, on the left and
## right sides (each side its own drawing, never turned) and at the two near corners. Side and corner ones show only in a
## biome whose sides have no fog ([member EdgeFogSettings.at_sides]).
@export var edge_front: Array[SceneryArt] = []
@export var edge_left: Array[SceneryArt] = []
@export var edge_right: Array[SceneryArt] = []
@export var edge_corner_left: SceneryArt
@export var edge_corner_right: SceneryArt
## How thick the ground looks at the near border, in metres: that much of a drawn band of soil ([member edge_band]) stands
## under the floor, with the ragged [member edge_foot] below it instead of [member edge_front]. 0 = no band, only the
## hanging pieces. Never more than the band's drawings are high.
@export_range(0.0, 4.0, 0.05, "suffix:m") var edge_thickness: float = 0.0
## The band's drawings, 32 pixels wide, full from side to side, any one going on into any other.
@export var edge_band: Array[SceneryArt] = []
## The ragged pieces hanging below the band, 32 pixels wide.
@export var edge_foot: Array[SceneryArt] = []
## At a corner where the side sinks into fog the underside rises over this many metres, so the band's end is lost in it
## (0 = a straight end), and this share of the thickness is left at the corner.
@export_range(0.0, 8.0, 0.25, "suffix:m") var edge_band_rise: float = 3.0
@export_range(0.0, 1.0, 0.05) var edge_band_end: float = 0.3
## The most the floor's drawing runs out past its side borders and its near border, in metres (only to look at).
@export_range(0.0, 0.6, 0.01) var edge_lip_side: float = 0.4
@export_range(0.0, 0.3, 0.01) var edge_lip_near: float = 0.15
## Small plants and stones standing on the rim, where the witch cannot walk.
@export var edge_plants: Array[SceneryArt] = []
## Metres between two hanging pieces along a side edge (less than their height, so they overlap).
@export_range(0.25, 2.0, 0.05) var edge_side_spacing: float = 0.75
## The share of a side piece's width that is tucked under the floor, so the pieces do not stick out like teeth.
@export_range(0.0, 0.8, 0.05) var edge_side_tuck: float = 0.0
## How bright the side pieces are beside the front ones (they face away from the light).
@export_range(0.2, 1.0, 0.05) var edge_side_shade: float = 1.0
## Metres of rim per spot for a plant or stone, and the share of the spots that get one.
@export_range(0.5, 8.0, 0.1) var edge_plant_spacing: float = 1.6
@export_range(0.0, 1.0, 0.05) var edge_plant_chance: float = 0.55


## The floor tiles of the room with [param seed_value]: some tiles of one group, the same every time. Empty when
## no group has a drawn tile.
func room_base(seed_value: int) -> Array[SceneryArt]:
	var usable: Array[FloorTileGroup] = []
	var weights := PackedFloat32Array()
	for group: FloorTileGroup in groups:
		if group != null and group.weight > 0.0 and not group.drawn().is_empty():
			usable.append(group)
			weights.append(group.weight)
	var found: Array[SceneryArt] = []
	if usable.is_empty():
		return found
	var drawn: Array[SceneryArt] = usable[FloorTilePlan.weighted(weights, seed_value)].drawn()
	for index: int in FloorTilePlan.subset(drawn.size(), tiles_per_room, seed_value):
		found.append(drawn[index])
	return found


## The drawn ones of [param pieces].
static func drawn(pieces: Array[SceneryArt]) -> Array[SceneryArt]:
	var found: Array[SceneryArt] = []
	for piece: SceneryArt in pieces:
		if piece != null and not piece.is_placeholder():
			found.append(piece)
	return found


## True when the near border shows a thick band of ground.
func has_band() -> bool:
	return edge_thickness > 0.0 and not drawn(edge_band).is_empty()


## True when the light shafts have all three drawings.
func has_shafts() -> bool:
	return [shaft, shaft_edge_left, shaft_edge_right].all(
			func(art: SceneryArt) -> bool: return art != null and not art.is_placeholder())


## True while no ground tile is drawn: patches, overlays and shafts lie only over drawn tiles.
func is_empty() -> bool:
	for group: FloorTileGroup in groups:
		if group != null and not group.drawn().is_empty():
			return false
	return true
