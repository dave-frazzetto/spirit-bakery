class_name AbyssLook
extends Resource
## How the abyss of a [DungeonBiome] looks (`data/dungeon/abyss_look.tres`, `data/dungeon/biomes/*_look.tres`), applied by
## [RoomWorld] to every dungeon room as it loads:
## the light and fog, the flagstone floors (the sections keep their plain pieces; the look restyles them; walls are
## not restyled: fog lies over the ones at the floor's edge, see [EdgeFogSettings]), the cave round the room ([CaveBackdrop]: cliffs under the floor, spires rising from the pit, far walls,
## eyes in the dark, drifting motes) and the vignette. Looks only: nothing here changes a room's plan, its fights or a
## save. The bakery and the shop front never use it.

@export_group("Light and fog")
## The colour of the void: the background, and the colour everything sinks into with distance.
@export var void_color: Color = Color(0.035, 0.02, 0.06)
@export var ambient_color: Color = Color(0.55, 0.45, 0.75)
@export_range(0.0, 2.0, 0.01) var ambient_energy: float = 0.42
## The cold light from above (the world's sun).
@export var moon_color: Color = Color(0.62, 0.6, 0.95)
@export_range(0.0, 2.0, 0.01) var moon_energy: float = 0.55
@export var fog_enabled: bool = true
## Fog grows from this distance from the camera to full at [member fog_end] (metres).
@export_range(0.0, 100.0, 0.5) var fog_begin: float = 22.0
@export_range(1.0, 200.0, 0.5) var fog_end: float = 75.0
## How thick the fog gets at [member fog_end] (1 = everything beyond is the void colour).
@export_range(0.0, 1.0, 0.01) var fog_density: float = 1.0
## Bloom over the whole screen. Off in every biome: about 6 ms a frame on a sharp laptop screen, and the lamps' glows are
## drawings of their own ([GlowSprite]). Ticked in one look only, its shaders are warmed up by themselves.
@export var glow_enabled: bool = false
@export_range(0.0, 4.0, 0.05) var glow_intensity: float = 0.9
@export_range(0.0, 1.0, 0.01) var glow_bloom: float = 0.05

@export_group("Floor")
## Turn the rooms' floors into flagstones.
@export var restyle_rooms: bool = true
@export var floor_tint: Color = Color(0.34, 0.31, 0.38)
@export var moss_color: Color = Color(0.36, 0.06, 0.13)
@export_range(0.0, 1.0, 0.01) var moss_amount: float = 0.26
@export_range(0.2, 4.0, 0.05) var slab_metres: float = 0.95

@export_group("Cave")
## Build the cave round the room (cliffs, spires, far walls); off: the plain void.
@export var cave_enabled: bool = true
@export var rock_color: Color = Color(0.27, 0.21, 0.34)
## What the rock sinks to with depth (keep it near [member void_color]).
@export var deep_color: Color = Color(0.03, 0.015, 0.05)
## The faint light on the rock's edges.
@export var rim_color: Color = Color(0.5, 0.12, 0.3)
@export_range(0.0, 2.0, 0.05) var rim_strength: float = 0.6
## How far the cliffs under the floor reach down, in metres (they fade into the dark before that).
@export_range(1.0, 60.0, 0.5) var cliff_depth: float = 14.0
## How far down the rock fades to [member deep_color], in metres below the floor.
@export_range(0.5, 60.0, 0.5) var fade_depth: float = 8.0
## Above 0 the cliffs under the floor are not rock to look at: they take [member deep_color] within this many metres, so
## no upright box edge shows against a bright fog (under the hanging edge's drawings). 0 = rock like the rest.
@export_range(0.0, 10.0, 0.1) var cliff_fade_depth: float = 0.0
## 1 = the rock is not lit: flat shapes of [member rock_color] sinking to [member deep_color], vague in a bright fog.
@export_range(0.0, 1.0, 0.05) var cave_haze: float = 0.0
## Rock teeth hanging under the floor's edges, per metre of edge.
@export_range(0.0, 2.0, 0.05) var underhang_per_metre: float = 0.35
## Spires rising from the pit round the room, per metre of the room's outline.
@export_range(0.0, 2.0, 0.05) var spires_per_metre: float = 0.3
## The band round the room the spires stand in: from this many metres outside the floor ...
@export_range(1.0, 40.0, 0.5) var spire_near: float = 3.5
## ... to this many.
@export_range(2.0, 80.0, 0.5) var spire_far: float = 22.0
## The highest a spire's tip may rise above the floor beyond the room's far side (north), and at its sides.
@export_range(-10.0, 20.0, 0.5) var spire_max_height_far: float = 7.0
@export_range(-10.0, 20.0, 0.5) var spire_max_height_side: float = 2.0
## Spires on the near side (between the camera and the room) keep their tips this far below the floor.
@export_range(0.5, 20.0, 0.5) var spire_near_side_depth: float = 2.0
## The cave's far walls: how many metres outside the floor they stand, and how high they rise above it.
@export_range(5.0, 120.0, 0.5) var far_wall_distance: float = 34.0
@export_range(0.0, 60.0, 0.5) var far_wall_height: float = 16.0

## Faint glows deep in the pit (lava far below, or something worse), so the dark has depth; 0 = none. Not used with
## [member round_platform].
@export_range(0, 12) var pit_glows: int = 4
@export var pit_glow_color: Color = Color(0.4, 0.05, 0.14, 0.55)
## Size of one glow in metres (random between half of it and all of it).
@export_range(1.0, 80.0, 0.5) var pit_glow_size: float = 26.0

@export_group("Round the platform")
## On: the glows and spires stand close round the floor's own edge, also in the gaps between two arms of a room
## ([AbyssPlan]), the glows and their rocks below the floor; [member pit_glows] is not used. Off: they lie anywhere round the whole room.
@export var round_platform: bool = false
## One glow for this many metres of the floor's edge.
@export_range(3.0, 60.0, 0.5) var glow_every: float = 10.0
## How far below the floor a glow lies, in metres (least, most).
@export var glow_depth: Vector2 = Vector2(4.0, 8.0)
## How far off the platform's edge a glow's middle is seen, in metres (least, most). The edge fog covers the first 3 or so.
@export var glow_off: Vector2 = Vector2(4.0, 8.0)
## Rocks standing in front of each glow, seen as dark shapes against it.
@export_range(0, 6) var glow_rocks: int = 2

@export_group("Eyes in the dark")
## Pairs of eyes that watch from the cave and blink now and then (0 = none).
@export_range(0, 24) var eye_pairs: int = 5
@export var eye_color: Color = Color(1.0, 0.16, 0.12)
## Seconds between blinks (random between the two).
@export_range(0.5, 20.0, 0.1) var blink_min_seconds: float = 2.5
@export_range(0.5, 30.0, 0.1) var blink_max_seconds: float = 7.0

@export_group("Motes")
## Glowing specks drifting over the floor, per square metre (capped by [member max_motes]).
@export_range(0.0, 0.5, 0.005) var motes_per_square_metre: float = 0.05
@export_range(0, 400) var max_motes: int = 160
@export var mote_color_a: Color = Color(1.0, 0.35, 0.4, 0.9)
@export var mote_color_b: Color = Color(0.7, 0.55, 1.0, 0.8)

@export_group("Vignette")
@export_range(0.0, 1.0, 0.01) var vignette_strength: float = 0.65
@export var vignette_color: Color = Color(0.02, 0.005, 0.04)

@export_group("Prop lights")
## At most this many cosmetic props light the room (the compatibility renderer lights a mesh with 8 lights at most).
@export_range(0, 8) var max_prop_lights: int = 6
