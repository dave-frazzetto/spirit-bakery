extends GutTest
## Which biome a room has (DungeonBiomes), how far the parasite is in a drawing (InfectionPick) and which texture that
## is (SceneryArt). Shares and levels are fixtures; the real biomes are only checked for being complete.

const MAP_SETTINGS: MapGenerationSettings = preload("res://data/dungeon/map_generation_settings.tres")
const ROOM_WORLD: PackedScene = preload("res://features/dungeon/world/room_world.tscn")


func _biome(id: StringName, from_level: int, final_room: bool = false) -> DungeonBiome:
	var biome := DungeonBiome.new()
	biome.id = id
	biome.from_level = from_level
	biome.for_final_room = final_room
	return biome


func _fixture() -> Array[DungeonBiome]:
	# Out of order on purpose.
	return [_biome(&"boss", 1, true), _biome(&"deep", 5), _biome(&"top", 1), _biome(&"middle", 3)]


func _node(level: int, is_final: bool = false, kind: MapNodeData.Kind = MapNodeData.Kind.ALTAR) -> MapNodeData:
	var node := MapNodeData.new()
	node.level = level
	node.is_final = is_final
	node.kind = kind
	return node


## The real list, as the game's room world has it.
func _real_biomes() -> Array[DungeonBiome]:
	var world: RoomWorld = autofree(ROOM_WORLD.instantiate())
	return world.biomes


func _infected(light: float, heavy: float, near_boss: float = 0.0) -> DungeonBiome:
	var biome := DungeonBiome.new()
	biome.infection_light = light
	biome.infection_heavy = heavy
	biome.infection_near_boss = near_boss
	biome.infection_boss_radius = 10.0
	return biome


## How many of 2000 neighbouring places are clean, light and heavy.
func _counts(biome: DungeonBiome, seed_value: int, boss_distance: float = INF) -> Array[int]:
	var counts: Array[int] = [0, 0, 0]
	for i: int in 2000:
		counts[InfectionPick.pick(Vector2(i % 50, i / 50) * 0.5, seed_value, biome, boss_distance)] += 1
	return counts


func test_a_biome_lasts_until_the_next_one_starts() -> void:
	var ids: Array[StringName] = []
	for level: int in range(1, 8):
		ids.append(DungeonBiomes.for_node(_fixture(), _node(level)).id)
	assert_eq(ids, [&"top", &"top", &"middle", &"middle", &"deep", &"deep", &"deep"] as Array[StringName])


func test_the_final_room_is_the_boss_biome_but_a_start_never_is() -> void:
	assert_eq(DungeonBiomes.for_node(_fixture(), _node(7, true)).id, &"boss")
	assert_eq(DungeonBiomes.for_node(_fixture(), _node(1, true, MapNodeData.Kind.START)).id, &"top", "the prologue's only room")
	var no_boss: Array[DungeonBiome] = [_biome(&"top", 1), _biome(&"deep", 5)]
	assert_eq(DungeonBiomes.for_node(no_boss, _node(7, true)).id, &"deep")


func test_no_node_gives_the_first_biome_and_no_biomes_give_none() -> void:
	assert_eq(DungeonBiomes.for_node(_fixture(), null).id, &"top")
	assert_null(DungeonBiomes.for_node([], _node(3)))


func test_the_real_biomes_are_complete_and_cover_every_level_once() -> void:
	var biomes: Array[DungeonBiome] = _real_biomes()
	var ids: Dictionary[StringName, bool] = {}
	var starts: Dictionary[int, bool] = {}
	var finals: int = 0
	for biome: DungeonBiome in biomes:
		ids[biome.id] = true
		if biome.for_final_room:
			finals += 1
		else:
			assert_false(starts.has(biome.from_level), "%s starts on a level of its own" % biome.id)
			starts[biome.from_level] = true
		assert_not_null(biome.look, "%s look" % biome.id)
		assert_not_null(biome.floor_tiles, "%s floor" % biome.id)
		assert_not_null(biome.edge_fog, "%s edge fog" % biome.id)
		assert_not_null(biome.inner_walls, "%s walls" % biome.id)
		assert_not_null(biome.gates, "%s gates" % biome.id)
		assert_lte(biome.infection_light + biome.infection_heavy, 1.0, "%s shares" % biome.id)
	assert_eq(ids.size(), biomes.size(), "unique ids")
	assert_eq(finals, 1, "one biome for the final room")
	assert_true(starts.has(1), "the first level has a biome")
	var map: DungeonMapData = MapBuilder.build(MAP_SETTINGS, 5).map
	for node: MapNodeData in map.nodes:
		assert_eq(DungeonBiomes.for_node(biomes, node).for_final_room, node.is_final, "%s" % node.id)


func test_infection_follows_the_biomes_shares_and_is_stable() -> void:
	var biome: DungeonBiome = _infected(0.3, 0.1)
	for seed_value: int in [1, 77, -5, 4000000123]:
		var counts: Array[int] = _counts(biome, seed_value)
		assert_almost_eq(counts[InfectionPick.LIGHT] / 2000.0, 0.3, 0.05, "light, seed %d" % seed_value)
		assert_almost_eq(counts[InfectionPick.HEAVY] / 2000.0, 0.1, 0.05, "heavy, seed %d" % seed_value)
		assert_eq(_counts(biome, seed_value), counts, "the same again")
	assert_eq(_counts(_infected(0.0, 0.0), 1), [2000, 0, 0] as Array[int], "no shares, all clean")
	assert_eq(_counts(_infected(0.0, 1.0), 1), [0, 0, 2000] as Array[int], "all heavy")
	assert_eq(InfectionPick.pick(Vector2.ONE, 1, null), InfectionPick.CLEAN, "no biome")


func test_infection_only_gets_worse_towards_the_boss() -> void:
	var biome: DungeonBiome = _infected(0.2, 0.1, 0.6)
	for i: int in 200:
		var at := Vector2(i, i * 2) * 0.5
		var last: int = InfectionPick.pick(at, 9, biome)
		assert_eq(InfectionPick.pick(at, 9, biome, 10.0), last, "nothing changes at the radius")
		for distance: float in [8.0, 5.0, 2.0, 0.0]:
			var now: int = InfectionPick.pick(at, 9, biome, distance)
			assert_gte(now, last)
			last = now
	assert_almost_eq(_counts(biome, 9, 0.0)[InfectionPick.HEAVY] / 2000.0, 0.7, 0.05)


func test_a_drawing_without_infected_versions_stays_clean() -> void:
	var art := SceneryArt.new()
	assert_null(art.texture_at(InfectionPick.HEAVY), "a placeholder has none")
	art.texture = PlaceholderTexture2D.new()
	assert_eq(art.texture_at(InfectionPick.LIGHT), art.texture)
	assert_eq(art.texture_at(InfectionPick.HEAVY), art.texture)
	art.infected_1 = PlaceholderTexture2D.new()
	assert_eq(art.texture_at(InfectionPick.CLEAN), art.texture)
	assert_eq(art.texture_at(InfectionPick.LIGHT), art.infected_1)
	assert_eq(art.texture_at(InfectionPick.HEAVY), art.texture, "only the heavy one is missing")
