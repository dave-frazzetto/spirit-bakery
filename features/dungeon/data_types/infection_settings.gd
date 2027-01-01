class_name InfectionSettings
extends Resource
## How far the parasite has got at each depth (`data/dungeon/infection.tres`): the shares of a room's drawings shown
## infected. They rise evenly from the first map level to the last, and in the boss room on from there to the shares
## right beside the boss; a biome may show only a part of them ([member DungeonBiome.infection_multiplier]). Heavily infected drawings carry the parasite's eye wherever one fits.

## The map levels the shares start and end at; a room before or after them takes the nearest one's.
@export_range(1, 99) var first_level: int = 1
@export_range(1, 99) var last_level: int = 7
## Share of the drawings shown lightly infected (`_infected_1`) on the first level (x) and on the last (y).
@export var light: Vector2 = Vector2.ZERO
## The same for heavily infected (`_infected_2`): the ones with an eye.
@export var heavy: Vector2 = Vector2.ZERO

@export_group("Boss room")
## The shares right beside the boss. Together at most 1, and neither smaller than on the last level.
@export_range(0.0, 1.0, 0.01) var light_beside_boss: float = 0.0
@export_range(0.0, 1.0, 0.01) var heavy_beside_boss: float = 0.0
## Share of the floor's squares taken by the parasite that show it there; elsewhere it is the tiles' own
## ([member FloorTileSet.infection_share]).
@export_range(0.0, 1.0, 0.01) var floor_beside_boss: float = 0.0
## How far from the boss, in metres, the climb begins, and how far from him it is over (his whole arena).
@export_range(0.5, 120.0, 0.5) var boss_radius: float = 10.0
@export_range(0.0, 60.0, 0.5) var boss_full_radius: float = 0.0


## The light (x) and heavy (y) share on map level [param level], [param boss_distance] metres from the boss (INF: no
## boss in this room).
func shares(level: int, boss_distance: float = INF) -> Vector2:
	var depth: float = 1.0
	if last_level > first_level:
		depth = clampf(float(level - first_level) / (last_level - first_level), 0.0, 1.0)
	var at_depth := Vector2(lerpf(light.x, light.y, depth), lerpf(heavy.x, heavy.y, depth))
	return at_depth.lerp(Vector2(light_beside_boss, heavy_beside_boss), closeness(boss_distance))


## How far the climb has got [param boss_distance] metres from the boss: 0 where it begins and farther out, 1 beside him.
func closeness(boss_distance: float) -> float:
	return clampf((boss_radius - boss_distance) / maxf(boss_radius - boss_full_radius, 0.01), 0.0, 1.0)
