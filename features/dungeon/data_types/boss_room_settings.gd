class_name BossRoomSettings
extends Resource
## How the parasite holds the boss room (`data/dungeon/biomes/boss_room.tres`), used by [BossGloom]: the dark round the
## boss, which pulls back once he is beaten, and where his growths lie. The drawings are the biome's
## ([member DungeonBiome.growths_flat], [member DungeonBiome.growths_standing]).

@export_group("Dark")
## How far the dark reaches over the floor and walls from the boss, in metres (its steps included).
@export_range(0.0, 40.0, 0.5) var floor_radius: float = 9.0
## How far it reaches round the platform: the void, the rock and the fog over the edge walls.
@export_range(0.0, 60.0, 0.5) var void_radius: float = 13.0
## How far beyond the boss, to the north, the dark round the platform ends: past the far edge of his floor.
@export_range(0.0, 60.0, 0.5) var void_beyond: float = 7.0
## Metres a step of darkness is wide, and how many steps there are.
@export_range(0.25, 8.0, 0.25) var band: float = 1.5
@export_range(1, 6) var steps: int = 3
## How far the border wanders, in metres.
@export_range(0.0, 6.0, 0.1) var ragged: float = 1.6
## What the drawings of floor and walls are multiplied by in the deepest step.
@export var tint: Color = Color(0.36, 0.36, 0.5)
## The dark abyss: the void, rock and fog round the boss.
@export var void_color: Color = Color(0.082, 0.067, 0.122)
## How long the dark takes to pull back once the boss is beaten, in seconds.
@export_range(0.0, 10.0, 0.1) var lift_seconds: float = 2.5

@export_group("Growths")
## How far from the boss the cut ends of the long roots lie, in metres (under the mass).
@export_range(0.0, 6.0, 0.05) var root_distance: float = 1.1
## How far from the boss a second ring lies, in metres: each long root once more, its cut end under a mass of its own. One
## that would touch the pentagram is left out. 0 = no second ring.
@export_range(0.0, 12.0, 0.1) var outer_distance: float = 0.0
## Where what stands about him is put, in metres from him (x to the right, y towards the camera). A place off the floor,
## in a wall or in front of a door stays empty.
@export var standing_at: Array[Vector2] = []
