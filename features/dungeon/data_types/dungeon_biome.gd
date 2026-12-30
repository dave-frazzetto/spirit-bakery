class_name DungeonBiome
extends Resource
## One biome of the dungeon (`data/dungeon/biomes/*.tres`): everything that makes its rooms look different, and nothing
## else. [RoomWorld] picks it from the map node when a room loads ([DungeonBiomes]); it is never part of a room's plan,
## its recipe or a save. A slot left empty draws nothing.

@export var id: StringName = &""
@export var display_name: String = ""

@export_group("Where")
## The first map level of this biome; it lasts until the next biome's first level.
@export_range(1, 99) var from_level: int = 1
## The biome of the final (boss) room, whatever its level; [member from_level] is not used then.
@export var for_final_room: bool = false

@export_group("Abyss")
## The 3D abyss round the room: light, fog and void colour, cliffs and rock, bloom, vignette. Never empty.
@export var look: AbyssLook

@export_group("Flying creatures")
## Small birds far away in the fog ([BiomeAir]), strips of frames. Each direction is its own drawing, never mirrored.
@export var birds_left: Array[SceneryArt] = []
@export var birds_right: Array[SceneryArt] = []
## How many birds fly round a room (0 = none).
@export_range(0, 12) var bird_count: int = 0
## How much of a bird shows (1 = as drawn): only a shadow in the fog.
@export_range(0.0, 1.0, 0.01) var bird_alpha: float = 0.25
## How far the colours of birds and huge creatures are pulled towards the fog's ([member AbyssLook.void_color]): 0 = as drawn.
@export_range(0.0, 1.0, 0.05) var bird_fog_tint: float = 0.8
## The slowest and the fastest a bird glides, in metres per second.
@export var bird_speed: Vector2 = Vector2(1.0, 2.0)
## How much of the witch's walk the birds go along with: 0 = they stay where they are in the room, 1 = they never fall
## behind on the screen. In between they slide by more slowly than the platform, as far things do.
@export_range(0.0, 1.0, 0.05) var bird_follow: float = 0.6
## Frames in a bird's strip, and how many of them show per second.
@export_range(1, 16) var bird_frames: int = 4
@export_range(0.0, 24.0, 0.5) var bird_fps: float = 5.0
## Huge creatures that fly past now and then, one at a time and never in a fight; strips as above.
@export var huge_left: Array[SceneryArt] = []
@export var huge_right: Array[SceneryArt] = []
## Seconds of exploring from one to the next, on average (0 = none).
@export_range(0.0, 600.0, 1.0) var huge_every_seconds: float = 0.0
## How uneven that time is, as a share of it: 0.6 = from 40% to 160% of the average.
@export_range(0.0, 1.0, 0.05) var huge_spread: float = 0.6
## How dark the shadow is. Enemies, spots and the witch must stay easy to see under it.
@export_range(0.0, 0.4, 0.01) var huge_alpha: float = 0.2
## Metres per second.
@export_range(0.5, 10.0, 0.1) var huge_speed: float = 2.5
## Share of them that glide over the platform; the others fly through the air beside it, when its edge is near.
@export_range(0.0, 1.0, 0.05) var huge_over_share: float = 0.6
## Seconds one takes to fade out when a fight starts.
@export_range(0.0, 3.0, 0.1) var huge_fade_seconds: float = 0.6
## Frames in a huge creature's strip, and how many of them show per second.
@export_range(1, 16) var huge_frames: int = 6
@export_range(0.0, 24.0, 0.5) var huge_fps: float = 4.0

@export_group("Platform")
## The ground and the pieces hanging at its edge. Never empty.
@export var floor_tiles: FloorTileSet
## The fog over the edge walls (empty: the walls stay drawn as plain boxes).
@export var edge_fog: EdgeFogSettings
## The low walls and columns (empty: plain boxes).
@export var inner_walls: InnerWallSet
@export var gates: GateSet
@export var clusters: ClusterSet
## Patches of tall grass that cover the witch while she walks through (empty: none).
@export var tall_grass: TallGrassSet
## Dark shapes close to the camera in the screen's corners ([ForegroundShapes]): these stand in the bottom left one.
@export var foreground_left: Array[SceneryArt] = []
## These hang from the top right corner. Nothing stands bottom right: the HUD and the touch buttons are there.
@export var foreground_top_right: Array[SceneryArt] = []
## Shapes that hang from the top left corner, one more per room.
@export var foreground_top_left: Array[SceneryArt] = []
## Screen pixels (of the 1080 high canvas) per pixel of those drawings.
@export_range(1, 6) var foreground_scale: int = 2
## How much of a shape stays while the witch or something to find is under it.
@export_range(0.0, 1.0, 0.05) var foreground_see_through: float = 0.3

@export_group("Boss room")
## The dark round the boss and where his growths stand ([BossGloom]); only the boss room has one.
@export var boss_room: BossRoomSettings

@export_group("Brightness")
## What the colours of the floor's drawings are multiplied by (1 = as drawn).
@export_range(0.0, 2.0, 0.01) var floor_brightness: float = 1.0
## The same for the low walls, columns and gates.
@export_range(0.0, 2.0, 0.01) var wall_brightness: float = 1.0

@export_group("Parasite")
## Share of the drawings shown lightly infected (`_infected_1`) and heavily infected (`_infected_2`), see
## [InfectionPick]; the rest is clean.
@export_range(0.0, 1.0, 0.01) var infection_light: float = 0.0
@export_range(0.0, 1.0, 0.01) var infection_heavy: float = 0.0
## Added to the heavy share right beside the boss; it fades to nothing at [member infection_boss_radius].
@export_range(0.0, 1.0, 0.01) var infection_near_boss: float = 0.0
## How far from the boss the parasite is thicker, in metres.
@export_range(0.5, 40.0, 0.5) var infection_boss_radius: float = 10.0
## Red growths lying on the floor (they stay in a fight): the mass under the boss first, then the long roots reaching from
## it, each with its cut end at [member SceneryArt.anchor_px]. And what stands or lies about him and leaves in a fight
## (standing growths, dead birds), taken in turn by [member BossRoomSettings.standing_at]. [BossGloom] places them.
@export var growths_flat: Array[SceneryArt] = []
@export var growths_standing: Array[SceneryArt] = []
