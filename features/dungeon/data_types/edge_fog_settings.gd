class_name EdgeFogSettings
extends Resource
## The fog a dungeon room's edges sink into, in the colour of the biome's void: black in the forest and the caves, pale in
## the sunlit depths and the boss room. It lies on the far border and, with [member at_sides], on the left and right ones,
## thins out over the floor and melts away over the pit; at the near side the floor ends at the drawn drop ([FloorEdge]).
## Drawn as a few drifting layers, one above the other ([EdgeFog]). Walls with floor on every side get none: they are drawn
## as flat pieces ([InnerWallSet]). Looks only: never changes collision or rules.

## How thick the lowest layer is on the border (1 = nothing shows through).
@export_range(0.0, 1.0, 0.01) var density: float = 1.0
## The left and right sides sink into the fog too, instead of ending at a drawn drop.
@export var at_sides: bool = true

@export_group("Reach")
## Metres from the border over the floor in which it is at its thickest (the edge walls are 0.5 m deep), and over which it
## then fades.
@export_range(0.0, 3.0, 0.05) var floor_solid: float = 0.4
@export_range(0.1, 4.0, 0.05) var floor_fade: float = 1.3
## The same two out over the pit.
@export_range(0.0, 6.0, 0.05) var pit_solid: float = 0.8
@export_range(0.1, 8.0, 0.05) var pit_fade: float = 3.2

@export_group("Layers")
## Layers on a computer and in touch mode, each [member layer_height] metres above the last. More look deeper and cost more.
@export_range(1, 6) var layers: int = 4
@export_range(1, 6) var layers_touch: int = 2
@export_range(0.05, 1.0, 0.01) var layer_height: float = 0.28
## How much less each layer reaches than the one below it, in metres, and how thick it is as a share of the lowest one.
## Only the lowest one lies over the floor, the others rise beyond it.
@export_range(0.0, 1.5, 0.01) var layer_step_back: float = 0.2
@export_range(0.0, 1.0, 0.01) var layer_density: float = 0.55

@export_group("Wisps")
## How far the wisps push the fog's border in and out, as a share of its fade (0 = a smooth fade).
@export_range(0.0, 2.0, 0.01) var wisp_amount: float = 0.9
## Size of the wisps, in metres.
@export_range(0.2, 12.0, 0.05) var wisp_metres: float = 3.0
## How fast they drift, in metres per second.
@export_range(0.0, 2.0, 0.01) var drift_speed: float = 0.18
## The colour of the wisps' thick parts, and how much of it shows, so the fog is seen to move.
@export var wisp_color: Color = Color(0.13, 0.1, 0.22)
@export_range(0.0, 1.0, 0.01) var wisp_light: float = 0.5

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
	return at_sides and density > 0.0


## The farthest from a border the fog can be, in metres.
func reach() -> float:
	return maxf(floor_solid + floor_fade * (1.0 + wisp_amount * 0.5), pit_solid + pit_fade * (1.0 + wisp_amount * 0.5))
