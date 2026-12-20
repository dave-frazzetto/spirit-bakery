class_name MapKit
extends RefCounted
## In-memory map generation settings for the unit tests: a 7-level map with one-node ends, so the rules are tested on
## fixtures and never on the designer's `data/` numbers.


static func settings(levels: int = 7) -> MapGenerationSettings:
	var s := MapGenerationSettings.new()
	s.levels = levels
	s.edge_doors = 1
	s.edge = _node(&"n0_edge", MapNodeData.Kind.COMBAT, false)
	s.final = _node(&"n_final", MapNodeData.Kind.SHOP, true)
	s.perk_recipe = RoomRecipe.new()
	s.miniboss_recipe = RoomRecipe.new()
	s.stages = [_stage(2, 1, 1), _stage(3, 1, 2), _stage(4, 2, 3), _stage(levels - 1, 1, 3)]
	return s


static func _node(id: StringName, kind: MapNodeData.Kind, final: bool) -> MapNodeData:
	var node := MapNodeData.new()
	node.id = id
	node.kind = kind
	node.is_final = final
	node.recipe = recipe(true) if final else null
	node.room = null if final else PackedScene.new()
	return node


## A recipe whose settings can place a well in the final room (the map check demands it); [param node_well]: in the
## rooms of every other kind too (a node that may have a well).
static func recipe(with_well: bool, node_well: bool = false) -> RoomRecipe:
	var result := RoomRecipe.new()
	var gen := GenerationSettings.new()
	var stage := RoomStage.new()
	stage.well_chance = 1.0 if with_well else 0.0
	var scenario := RoomScenario.new()
	scenario.stages = [stage] as Array[RoomStage]
	gen.final_scenario = scenario
	if node_well:
		for kind: MapNodeData.Kind in [MapNodeData.Kind.CAULDRON, MapNodeData.Kind.CAMPFIRE, MapNodeData.Kind.ALTAR, MapNodeData.Kind.SHOP, MapNodeData.Kind.MINIBOSS]:
			var copy := RoomScenario.new()
			copy.kind = kind
			copy.stages = scenario.stages
			gen.scenarios.append(copy)
	result.settings = gen
	return result


static func _stage(from_level: int, low: int, high: int) -> MapStage:
	var stage := MapStage.new()
	stage.from_level = from_level
	stage.nodes = Vector2i(low, high)
	return stage


## A built map for [param run_seed] (null when none passed).
static func map(run_seed: int, s: MapGenerationSettings = null) -> DungeonMapData:
	var built: MapBuilder.Built = MapBuilder.build(s if s != null else settings(), run_seed)
	return built.map if built != null else null


## The map as text, one line per node: "level id kind>next,next" (for comparing two maps).
static func signature(m: DungeonMapData) -> String:
	var lines: PackedStringArray = []
	for node: MapNodeData in m.nodes:
		lines.append("%d %s %d>%s" % [node.level, node.id, int(node.kind), ",".join(Array(node.next).map(func(n: StringName) -> String: return String(n)))])
	return "\n".join(lines)
