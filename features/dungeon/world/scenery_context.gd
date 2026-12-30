class_name SceneryContext
extends RefCounted
## What [RoomWorld] tells the parts that dress a loaded room ([BiomeAir], [ForegroundShapes], [ClusterField], [FloorEdge],
## [BossGloom]): the biome, the seed and where everything stands. Made once per room, after its layout is in the tree and
## before the enemies move. Read only. Rects and points are on the ground in world x, z (Rect2 y = world z, north = -y).

var biome: DungeonBiome
## How deep the room is (its map level), and what the parasite's share is there (null: none).
var level: int = 1
var infection: InfectionSettings
## From the floor's shape, so a room is dressed the same every time it is built.
var seed_value: int = 0
## The floor-level ground patches (they may touch or overlap).
var floors: Array[Rect2] = []
## Every wall block, and of those the ones with floor on every side (low walls and columns).
var walls: Array[Rect2] = []
var inner_walls: Array[Rect2] = []
var doors: Array[ExitDoor] = []
var spots: Array[GatheringSpot] = []
var enemies: Array[WorldEnemy] = []
## Null when the room has none.
var well: SacrificialWell
var centrepiece: Centrepiece
var pentagram: Pentagram
var layout: RoomLayout
var witch: WorldWitch
var camera: Camera3D
## Where the witch enters.
var spawn: Vector2 = Vector2.ZERO
## Where the boss stands; [member has_boss] is false in every other room. Also set when he is already beaten.
var has_boss: bool = false
var boss_at: Vector2 = Vector2.ZERO


## What the colours of the floor's drawings are multiplied by in this room (biome and room).
func floor_brightness() -> float:
	return (biome.floor_brightness if biome != null else 1.0) * (layout.floor_brightness if layout != null else 1.0)


## The same for the low walls, columns and gates ([method SceneryLook.set_brightness]).
func wall_brightness() -> float:
	return (biome.wall_brightness if biome != null else 1.0) * (layout.wall_brightness if layout != null else 1.0)


## The infection (0 clean, 1 light, 2 heavy) of the piece standing at [param at]: pass it to
## [method SceneryArt.texture_at].
func infection_at(at: Vector2) -> int:
	if infection == null:
		return InfectionPick.CLEAN
	# The prologue's boss is no parasite: only the final room's draws it nearer.
	var from_boss: float = at.distance_to(boss_at) if has_boss and biome != null and biome.for_final_room else INF
	return InfectionPick.pick(at, seed_value, infection.shares(level, from_boss))
