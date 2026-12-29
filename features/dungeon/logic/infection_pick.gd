class_name InfectionPick
extends RefCounted
## How far the parasite has got into one drawing of a room: clean, light or heavy. Every piece of scenery asks here, so
## the shares are the biome's alone ([DungeonBiome], group Parasite). The same place, seed and biome always give the same
## answer. Which texture that is: [method SceneryArt.texture_at].

const CLEAN := 0
## `_infected_1`: a few red veins.
const LIGHT := 1
## `_infected_2`: red over a good part.
const HEAVY := 2

const _MASK := 0xffffffff


## The infection of the piece at [param at] (world x, z in metres). [param boss_distance] is how far the boss stands, in
## metres (INF: no boss). Closer to the boss a piece only ever gets worse.
static func pick(at: Vector2, seed_value: int, biome: DungeonBiome, boss_distance: float = INF) -> int:
	if biome == null:
		return CLEAN
	var heavy: float = biome.infection_heavy \
			+ biome.infection_near_boss * clampf(1.0 - boss_distance / biome.infection_boss_radius, 0.0, 1.0)
	var roll: float = _roll(Vector2i((at * 100.0).round()), seed_value)
	if roll < heavy:
		return HEAVY
	return LIGHT if roll < heavy + biome.infection_light else CLEAN


## A number from 0 up to 1 for the place [param cell] (in centimetres), evenly spread also between neighbours.
static func _roll(cell: Vector2i, seed_value: int) -> float:
	var h: int = seed_value & _MASK
	for part: int in [cell.x, cell.y]:
		h = ((h ^ (part & _MASK)) * 0x9E3779B1) & _MASK
		h = ((h ^ (h >> 16)) * 0x85EBCA6B) & _MASK
		h ^= h >> 13
	return float(h) / float(_MASK + 1)
