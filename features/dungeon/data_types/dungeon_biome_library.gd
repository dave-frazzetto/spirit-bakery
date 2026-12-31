class_name DungeonBiomeLibrary
extends Resource
## Every biome of the dungeon (`data/dungeon/biomes/biome_library.tres`): the one list that [RoomWorld] draws rooms from
## and [RoomPlanner] picks decorations by.

const DEFAULT_PATH := "res://data/dungeon/biomes/biome_library.tres"

@export var biomes: Array[DungeonBiome] = []

static var _default: DungeonBiomeLibrary


static func load_default() -> DungeonBiomeLibrary:
	if _default == null and ResourceLoader.exists(DEFAULT_PATH):
		_default = load(DEFAULT_PATH) as DungeonBiomeLibrary
	return _default
