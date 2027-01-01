extends GutTest
## Which biome a room has (DungeonBiomes), how far the parasite is in a drawing (InfectionPick) and which texture that
## is (SceneryArt). Shares and levels are fixtures; the real biomes and shares are only checked for being complete.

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


## Shares of 0.2 / 0.1 on level 3 rising to 0.4 / 0.3 on level 7, and 0.2 / 0.7 beside a boss.
func _infection() -> InfectionSettings:
	var infection := InfectionSettings.new()
	infection.first_level = 3
	infection.last_level = 7
	infection.light = Vector2(0.2, 0.4)
	infection.heavy = Vector2(0.1, 0.3)
	infection.light_beside_boss = 0.2
	infection.heavy_beside_boss = 0.7
	infection.boss_radius = 10.0
	return infection


## How many of 2000 neighbouring places are clean, light and heavy.
func _counts(shares: Vector2, seed_value: int) -> Array[int]:
	var counts: Array[int] = [0, 0, 0]
	for i: int in 2000:
		counts[InfectionPick.pick(Vector2(i % 50, i / 50) * 0.5, seed_value, shares)] += 1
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
	var kinds: Dictionary[int, bool] = {}
	var finals: int = 0
	for biome: DungeonBiome in biomes:
		ids[biome.id] = true
		kinds[biome.kind] = true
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
	assert_eq(ids.size(), biomes.size(), "unique ids")
	assert_eq(kinds.size(), DungeonBiome.Kind.size(), "each kind once, so decorations know every biome")
	assert_eq(finals, 1, "one biome for the final room")
	assert_true(starts.has(1), "the first level has a biome")
	var map: DungeonMapData = MapBuilder.build(MAP_SETTINGS, 5).map
	for node: MapNodeData in map.nodes:
		assert_eq(DungeonBiomes.for_node(biomes, node).for_final_room, node.is_final, "%s" % node.id)
		assert_eq(DungeonBiomes.kind_for_node(node), DungeonBiomes.for_node(biomes, node).kind, "%s: decorated for the biome it is drawn in" % node.id)


func test_infection_follows_its_shares_and_is_stable() -> void:
	for seed_value: int in [1, 77, -5, 4000000123]:
		var counts: Array[int] = _counts(Vector2(0.3, 0.1), seed_value)
		assert_almost_eq(counts[InfectionPick.LIGHT] / 2000.0, 0.3, 0.05, "light, seed %d" % seed_value)
		assert_almost_eq(counts[InfectionPick.HEAVY] / 2000.0, 0.1, 0.05, "heavy, seed %d" % seed_value)
		assert_eq(_counts(Vector2(0.3, 0.1), seed_value), counts, "the same again")
	assert_eq(_counts(Vector2.ZERO, 1), [2000, 0, 0] as Array[int], "no shares, all clean")
	assert_eq(_counts(Vector2(0.0, 1.0), 1), [0, 0, 2000] as Array[int], "all heavy")
	assert_eq(SceneryContext.new().infection_at(Vector2.ONE), InfectionPick.CLEAN, "no settings")


func test_the_shares_rise_evenly_with_depth_and_on_towards_the_boss() -> void:
	var infection: InfectionSettings = _infection()
	assert_almost_eq(infection.shares(3), Vector2(0.2, 0.1), Vector2.ONE * 0.001)
	assert_almost_eq(infection.shares(5), Vector2(0.3, 0.2), Vector2.ONE * 0.001, "halfway down")
	assert_almost_eq(infection.shares(7), Vector2(0.4, 0.3), Vector2.ONE * 0.001)
	assert_eq(infection.shares(1), infection.shares(3), "before the first level")
	assert_eq(infection.shares(9), infection.shares(7), "after the last")
	assert_eq(infection.shares(7, 10.0), infection.shares(7), "nothing changes at the radius")
	assert_almost_eq(infection.shares(7, 5.0), Vector2(0.3, 0.5), Vector2.ONE * 0.001)
	assert_almost_eq(infection.shares(7, 0.0), Vector2(0.2, 0.7), Vector2.ONE * 0.001)
	infection.boss_full_radius = 4.0
	assert_almost_eq(infection.shares(7, 3.9), Vector2(0.2, 0.7), Vector2.ONE * 0.001, "all of his arena")
	assert_almost_eq(infection.closeness(7.0), 0.5, 0.001)


func test_the_climb_to_the_boss_follows_his_corridor_only() -> void:
	var context := SceneryContext.new()
	context.infection = _infection()
	context.infection.floor_beside_boss = 0.8
	context.biome = _biome(&"boss", 1, true)
	context.has_boss = true
	context.approach = BossApproach.new()
	context.approach.start = Vector2(0, 8)
	context.approach.end = Vector2(0, 3)
	context.approach.arena_radius = 3.0
	assert_eq(context.boss_distance(Vector2(0, 5)), 5.0)
	assert_eq(context.boss_distance(Vector2(6, 5)), INF, "a room beside it")
	assert_almost_eq(context.floor_share(Vector2.ZERO, 0.1), 0.8, 0.001)
	assert_almost_eq(context.floor_share(Vector2(6, 5), 0.1), 0.1, 0.001)
	context.pentagram_at = Vector2(0, -2)
	assert_eq(context.floor_share(Vector2(0, -1), 0.1), 0.0, "clean under the pentagram")
	assert_gt(context.floor_share(Vector2(0, 2), 0.1), 0.1, "infected past it")
	context.pentagram_at = Vector2.INF
	context.has_boss = false
	assert_almost_eq(context.floor_share(Vector2.ZERO, 0.1), 0.1, 0.001, "no boss, no climb")


func test_a_drawing_only_gets_worse_with_larger_shares() -> void:
	var infection: InfectionSettings = _infection()
	for i: int in 200:
		var at := Vector2(i, i * 2) * 0.5
		var last: int = InfectionPick.CLEAN
		for shares: Vector2 in [infection.shares(3), infection.shares(5), infection.shares(7), infection.shares(7, 5.0),
				infection.shares(7, 0.0)]:
			var now: int = InfectionPick.pick(at, 9, shares)
			assert_gte(now, last)
			last = now


func test_only_the_final_rooms_boss_draws_the_parasite_nearer() -> void:
	var context := SceneryContext.new()
	context.infection = _infection()
	context.infection.heavy_beside_boss = 1.0
	context.infection.heavy = Vector2.ZERO
	context.level = 3
	context.has_boss = true
	context.biome = _biome(&"top", 1)
	assert_ne(context.infection_at(Vector2.ZERO), InfectionPick.HEAVY, "the prologue's")
	context.biome = _biome(&"boss", 7, true)
	assert_eq(context.infection_at(Vector2.ZERO), InfectionPick.HEAVY)


func test_a_biome_shows_only_its_part_of_the_infected_decorations_and_all_of_the_floors() -> void:
	var infected: Callable = func(multiplier: float, method: StringName) -> int:
		var context := SceneryContext.new()
		context.infection = _infection()
		context.level = 7
		context.seed_value = 9
		context.biome = _biome(&"part", 1)
		context.biome.infection_multiplier = multiplier
		var count: int = 0
		for i: int in 2000:
			count += 1 if context.call(method, Vector2(i % 50, i / 50) * 0.5) != InfectionPick.CLEAN else 0
		return count
	var all: int = infected.call(1.0, &"infection_at")
	assert_almost_eq(infected.call(0.5, &"infection_at") / float(all), 0.5, 0.08)
	assert_eq(infected.call(0.0, &"infection_at"), 0)
	assert_eq(infected.call(0.5, &"floor_infection_at"), all, "the floor keeps its own share")


func test_the_real_shares_rise_and_fit_together() -> void:
	var world: RoomWorld = autofree(ROOM_WORLD.instantiate())
	var infection: InfectionSettings = world.infection
	assert_not_null(infection)
	var last := Vector2.ZERO
	for level: int in range(1, MAP_SETTINGS.levels + 1):
		var shares: Vector2 = infection.shares(level)
		assert_gt(shares.x, last.x, "light, level %d" % level)
		assert_gt(shares.y, last.y, "heavy, level %d" % level)
		last = shares
	var beside: Vector2 = infection.shares(MAP_SETTINGS.levels, 0.0)
	assert_gt(beside.y, last.y, "more beside the boss")
	assert_gte(beside.x + beside.y, last.x + last.y)
	assert_lte(beside.x + beside.y, 1.001)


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
