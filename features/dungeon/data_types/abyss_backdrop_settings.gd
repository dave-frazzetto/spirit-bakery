class_name AbyssBackdropSettings
extends Resource
## The dark mist wall that hides the empty void past a room's edge from the low fight camera (SDD 9). Edit
## `data/dungeon/abyss_backdrop_settings.tres`. Only shown during depth fights; exploring is unchanged.

@export var enabled: bool = true
## Mist colour: a little lighter than the room's dark background, so the far side reads as a soft haze and not as a void.
@export var color: Color = Color(0.2, 0.14, 0.3)
## Metres between the floor's edge and a mist wall.
@export_range(0.0, 30.0, 0.5) var mist_margin: float = 3.0
## Height (metres) of a mist wall.
@export_range(1.0, 60.0, 0.5) var mist_height: float = 9.0
## Opacity at the bottom of a wall; it fades to 0 at the top.
@export_range(0.0, 1.0, 0.01) var mist_alpha: float = 0.95
@export var sides_north: bool = true
@export var sides_west: bool = true
@export var sides_east: bool = true
@export var sides_south: bool = false
