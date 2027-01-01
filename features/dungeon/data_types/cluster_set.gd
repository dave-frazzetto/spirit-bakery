class_name ClusterSet
extends Resource
## The small plants and stones a biome scatters over its floor in clusters ([ClusterField]): low, only to look at, and how
## they are spread ([ClusterPlan]) and move.

## The drawings that move when the witch touches them, picked by seed. At most 12 pixels high ([constant ClusterField.MAX_HEIGHT]), so they hide no
## enemy or ingredient (tall grass is a set of its own, [TallGrassSet]).
@export var pieces: Array[SceneryArt] = []
## The drawings that lie still (stones, roots): at most one in a group.
@export var stones: Array[SceneryArt] = []

@export_group("Spread")
## Groups for every 10 square metres of floor (fewer where there is no room left).
@export_range(0.0, 5.0, 0.05) var groups_per_10_square_metres: float = 0.85
## The fewest and the most drawings in a group.
@export var group_size: Vector2i = Vector2i(1, 4)
## How far from its first drawing a group reaches, in metres.
@export_range(0.1, 2.0, 0.05) var group_radius: float = 0.7
## The least distance between two groups' first drawings, in metres.
@export_range(0.0, 6.0, 0.1) var group_spacing: float = 2.0
## The least distance between two drawings, in metres.
@export_range(0.05, 1.0, 0.01) var piece_spacing: float = 0.26
## Share of a group's further drawings that is its first one again; the rest are picked freely.
@export_range(0.0, 1.0, 0.05) var same_share: float = 0.6
## The chance that a group has a stone in it.
@export_range(0.0, 1.0, 0.05) var stone_chance: float = 0.3
## Share of the groups that grow beside a wall or the floor's edge.
@export_range(0.0, 1.0, 0.05) var edge_share: float = 0.55
## How near a wall or an edge such a group starts, in metres.
@export_range(0.2, 3.0, 0.05) var edge_reach: float = 0.9

@export_group("Movement")
## How far the tips of what the witch touches sway, in pixels of the drawing. Nothing sways out of her reach
## ([member push_radius]).
@export_range(0.0, 3.0, 0.1) var sway_pixels: float = 0.9
@export_range(0.0, 6.0, 0.1) var sway_speed: float = 1.6
## How far the tips bend away from the witch, in pixels of the drawing.
@export_range(0.0, 3.0, 0.1) var push_pixels: float = 2.4
## How near she has to be, in metres.
@export_range(0.1, 3.0, 0.05) var push_radius: float = 0.9
