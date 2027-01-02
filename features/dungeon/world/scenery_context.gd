class_name SceneryContext
extends RefCounted
## What [RoomWorld] tells the parts that dress a loaded room ([BiomeAir], [ClusterField], [FloorEdge],
## [BossGloom]): the biome, the seed and where everything stands. Made once per room, after its layout is in the tree and
## before the enemies move. Read only. Rects and points are on the ground in world x, z (Rect2 y = world z, north = -y).

## Metres from the pentagram's middle within which no floor square shows the parasite (owner's rule: what the witch can
## use is free of it). Its reach and half a square's diagonal, so no square under the drawing is infected.
const PENTAGRAM_FLOOR_CLEAR := BossGloom.PENTAGRAM_REACH + 0.71

## The same for the small one where she arrives ([WayHome]).
const WAY_HOME_FLOOR_CLEAR := WayHome.RADIUS + 0.71

var biome: DungeonBiome
## How deep the room is (its map level), and what the parasite's share is there (null: none).
var level: int = 1
var infection: InfectionSettings
## From the floor's shape, so a room is dressed the same every time it is built.
var seed_value: int = 0
## The floor-level ground patches (they may touch or overlap).
var floors: Array[Rect2] = []
## The round floors of the room, and which of [member floors] are only their rows: those are drawn along the circle.
var rounds: Array[RoundFloor] = []
var round_rows: Array[Rect2] = []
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
## Where it lies; INF without one.
var pentagram_at: Vector2 = Vector2.INF
## Where the small pentagram that takes her home lies ([WayHome]); INF in a room without one.
var way_home_at: Vector2 = Vector2.INF
var layout: RoomLayout
var witch: WorldWitch
var camera: Camera3D
## Where the witch enters.
var spawn: Vector2 = Vector2.ZERO
## Where the boss stands; [member has_boss] is false in every other room. Also set when he is already beaten.
var has_boss: bool = false
var boss_at: Vector2 = Vector2.ZERO
## The way to the boss (null without one): only along it does the parasite draw nearer.
var approach: BossApproach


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
	var here: float = biome.infection_multiplier if biome != null else 1.0
	return InfectionPick.pick(at, seed_value, infection.shares(level, boss_distance(at)) * here)


## The infection of the floor's square at [param at]: by depth alone, whatever the biome's
## [member DungeonBiome.infection_multiplier]. [method floor_share] says whether the square shows it.
func floor_infection_at(at: Vector2) -> int:
	if infection == null:
		return InfectionPick.CLEAN
	return InfectionPick.pick(at, seed_value, infection.shares(level, boss_distance(at)))


## The share of the floor's squares at [param at] that show their infection: [param own] of the biome's tiles, more and
## more of them towards the boss, none under a pentagram.
func floor_share(at: Vector2, own: float) -> float:
	if at.distance_to(pentagram_at) < PENTAGRAM_FLOOR_CLEAR or at.distance_to(way_home_at) < WAY_HOME_FLOOR_CLEAR:
		return 0.0
	if infection == null:
		return own
	return lerpf(own, maxf(own, infection.floor_beside_boss), infection.closeness(boss_distance(at)))


## Metres from [param at] to the boss whose parasite spreads there; INF where none does.
func boss_distance(at: Vector2) -> float:
	# The prologue's boss is no parasite: only the final room's draws it nearer.
	if not has_boss or biome == null or not biome.for_final_room or (approach != null and not approach.contains(at)):
		return INF
	return at.distance_to(boss_at)
