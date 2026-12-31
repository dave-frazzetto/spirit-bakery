class_name DungeonBiomes
extends RefCounted
## Which [DungeonBiome] a room has. It goes strictly by the map node: its level, or the final room. Never stored: a
## resumed room asks again and gets the same one.


## The biome of [param node]'s room. No node (F6, probes): the first biome. The prologue's only node is the final one of
## its map but also its start, so it goes by its level. Null only when [param biomes] is empty.
static func for_node(biomes: Array[DungeonBiome], node: MapNodeData) -> DungeonBiome:
	if node == null:
		return for_level(biomes, 1)
	if node.is_final and not node.is_start():
		for biome: DungeonBiome in biomes:
			if biome != null and biome.for_final_room:
				return biome
	return for_level(biomes, node.level)


## The kind of [param node]'s biome in the shipped list: what decorations go by. The forest without a list.
static func kind_for_node(node: MapNodeData) -> DungeonBiome.Kind:
	var library: DungeonBiomeLibrary = DungeonBiomeLibrary.load_default()
	var biome: DungeonBiome = for_node(library.biomes, node) if library != null else null
	return biome.kind if biome != null else DungeonBiome.Kind.FOREST


## The biome of a room on [param level] that is not the final one: the one that starts last at or before it (before the
## first start: the first biome).
static func for_level(biomes: Array[DungeonBiome], level: int) -> DungeonBiome:
	var first: DungeonBiome = null
	var found: DungeonBiome = null
	for biome: DungeonBiome in biomes:
		if biome == null or biome.for_final_room:
			continue
		if first == null or biome.from_level < first.from_level:
			first = biome
		if biome.from_level <= level and (found == null or biome.from_level > found.from_level):
			found = biome
	return found if found != null else first
