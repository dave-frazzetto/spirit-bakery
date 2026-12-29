class_name EdgeFogSettings
extends Resource
## The dark fog lying where a dungeon room's edge walls are: at the far side the floor fades into the pit's darkness
## instead of ending at a drawn wall, and so it does at the left and right where [member side_density] is above 0. On the
## near side, and at the sides without fog, it ends at the drawn drop ([FloorEdge]). Fog only spreads over floor, so the
## pit and its rock stay in view. Walls with floor on every side get no fog: they are drawn as flat pieces
## ([InnerWallSet]). Looks only: never changes collision or rules.

## How far the fog reaches from a wall over the floor before it is gone, in metres.
@export_range(0.1, 4.0, 0.05) var feather: float = 1.1
## How dark the fog is where the wall stands (1 = the pit's colour, nothing shows through).
@export_range(0.0, 1.0, 0.01) var density: float = 1.0
## The same two for the left and right sides. Density 0 = no fog there: the hanging edge is drawn instead.
@export_range(0.1, 4.0, 0.05) var side_feather: float = 1.1
@export_range(0.0, 1.0, 0.01) var side_density: float = 0.0
## How ragged the fog's edge is (0 = a smooth fade).
@export_range(0.0, 1.0, 0.01) var wisp_amount: float = 0.45
## Size of the wisps, in metres.
@export_range(0.2, 6.0, 0.05) var wisp_metres: float = 1.6
## How fast the wisps drift, in metres per second.
@export_range(0.0, 1.0, 0.01) var drift_speed: float = 0.08

@export_group("Plants through the fog")
## Metres of fogged side per spot for one of the floor's edge plants or stones ([member FloorTileSet.edge_plants]), and
## the share of the spots that get one. Only where the sides have fog.
@export_range(0.5, 12.0, 0.1) var plant_spacing: float = 3.0
@export_range(0.0, 1.0, 0.05) var plant_chance: float = 0.5
## How far from the floor's border they stand, least and most, in metres: at the fog's inner edge (the walls are 0.5 m
## deep), so they stick out of it onto the ground.
@export var plant_inward: Vector2 = Vector2(0.55, 1.05)


## True when the left and right sides sink into fog instead of ending at a drawn drop.
func has_side_fog() -> bool:
	return side_density > 0.0
