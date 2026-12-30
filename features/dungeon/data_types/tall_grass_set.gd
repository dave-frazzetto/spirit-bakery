class_name TallGrassSet
extends Resource
## The patches of tall grass of a biome ([ClusterField]): thick groups of tall blades with thicker low clusters round them,
## where they may grow ([TallGrassPlan]) and how they move. Only to look at: no collision, and enemies see over it.

## The tall drawings, picked by seed: about 70% of the witch as she stands in the room, at most
## [constant ClusterField.MAX_TALL_HEIGHT] pixels, so her hat still shows.
@export var pieces: Array[SceneryArt] = []

@export_group("Patches")
## Patches for every 100 square metres of floor (at least one is tried for; fewer where there is no room left).
@export_range(0.0, 5.0, 0.1) var patches_per_100_square_metres: float = 0.6
## The most patches in a room.
@export_range(0, 20) var most_patches: int = 8
## Half the width of a patch, smallest and largest, in metres. North to south it is [member depth] of that.
@export var radius: Vector2 = Vector2(1.2, 2.0)
@export_range(0.3, 1.0, 0.05) var depth: float = 0.7
## The least distance between the middles of two patches, in metres.
@export_range(0.0, 20.0, 0.5) var patch_spacing: float = 8.0
## Between the rows of blades, and between two in a row, in metres.
@export_range(0.1, 1.0, 0.01) var row_spacing: float = 0.24
@export_range(0.1, 1.0, 0.01) var blade_spacing: float = 0.36

@export_group("Low grass round it")
## How far the low clusters (the biome's [member ClusterSet.pieces]) reach beyond the tall blades, in metres (0 = none).
@export_range(0.0, 3.0, 0.05) var rim: float = 0.7
## Between two of them, in metres.
@export_range(0.1, 1.0, 0.01) var rim_spacing: float = 0.34
## Share of the places that get one next to the blades; it thins out to none at the rim's outer end.
@export_range(0.0, 1.0, 0.05) var rim_share: float = 0.85

@export_group("Clear of")
## Metres kept from things (enemies' posts, spots, features, props, finds, the ways to the doors), on top of what a low
## cluster keeps.
@export_range(0.0, 3.0, 0.1) var clear: float = 0.9
## The same on the camera's side of them, where the blades would stand in front.
@export_range(0.0, 4.0, 0.1) var clear_camera_side: float = 1.6
## Metres kept from walls and from the end of the floor.
@export_range(0.0, 2.0, 0.05) var clear_edge: float = 0.4

@export_group("Movement")
## As in [ClusterSet], in pixels of the drawing; both together at most [constant ClusterField.TALL_PAD].
@export_range(0.0, 7.0, 0.1) var sway_pixels: float = 1.4
@export_range(0.0, 6.0, 0.1) var sway_speed: float = 1.3
@export_range(0.0, 7.0, 0.1) var push_pixels: float = 5.0
@export_range(0.1, 3.0, 0.05) var push_radius: float = 0.9
