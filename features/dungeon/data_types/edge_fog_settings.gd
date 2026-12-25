class_name EdgeFogSettings
extends Resource
## The dark fog lying where a dungeon room's edge walls are: the floor fades into the pit's darkness instead of
## ending at a drawn wall. Fog only spreads over floor, so the pit and its rock stay in view. Walls with floor on
## every side get no fog: they stay drawn as stone. Looks only: never changes collision or rules.

## How far the fog reaches from a wall over the floor before it is gone, in metres.
@export_range(0.1, 4.0, 0.05) var feather: float = 1.1
## How dark the fog is where the wall stands (1 = the pit's colour, nothing shows through).
@export_range(0.0, 1.0, 0.01) var density: float = 1.0
## How ragged the fog's edge is (0 = a smooth fade).
@export_range(0.0, 1.0, 0.01) var wisp_amount: float = 0.45
## Size of the wisps, in metres.
@export_range(0.2, 6.0, 0.05) var wisp_metres: float = 1.6
## How fast the wisps drift, in metres per second.
@export_range(0.0, 1.0, 0.01) var drift_speed: float = 0.08
## Colour of the stone of the inner walls, the ones that stay drawn.
@export var inner_wall_color: Color = Color(0.27, 0.22, 0.33)
