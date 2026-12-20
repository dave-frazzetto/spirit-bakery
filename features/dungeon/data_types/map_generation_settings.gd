class_name MapGenerationSettings
extends Resource
## Every number and rule of the dungeon map generator in one place (PRD `generated-dungeon-map`): how long a run is,
## how wide each level gets, which kind each node holds (every node between the edge and the final room holds a perk or
## the miniboss), and the rules every route must obey. Edit
## `data/dungeon/map_generation_settings.tres`. A run's map is built from the run's seed by [MapBuilder], so a run
## keeps one map (Continue rebuilds it) and a new run gets a new one.
##
## The map is layered: level 1 is [member edge], the last level is [member final], and every level between holds one
## or more nodes that link forward to one or two nodes of the next level (a split), where paths may meet again (a
## merge). Every route has [member levels] nodes.

@export var display_name: String = "The Abyss"
## Cards offered after each won combat.
@export var reward_pool: RewardPool

@export_group("Ends")
## The first stop (level 1): a hand-made room, its guard in the room scene. Copied for every map.
@export var edge: MapNodeData
## The last stop: the final room (a recipe; `is_final`). Copied for every map.
@export var final: MapNodeData
## Levels of the map, the edge and the final room included. Every route is this long.
@export_range(4, 20) var levels: int = 7
## Exit doors of the edge room (its hand-made scene decides): the second level has this many nodes.
@export_range(1, 2) var edge_doors: int = 1

@export_group("Rooms")
## The recipe of a node that promises a perk.
@export var perk_recipe: RoomRecipe
## The recipe of a miniboss node (a room with a den and its hard extra fight).
@export var miniboss_recipe: RoomRecipe

@export_group("Shape")
## Rows by level: how many nodes the level has. Each applies from its `from_level` until the next row starts; below the first row,
## the first row. The second level is as wide as [member edge_doors], the last has one node.
@export var stages: Array[MapStage] = []
## Most nodes any level may have (the rows' widths are capped at it; the map check rejects a wider level).
@export_range(1, 6) var max_width: int = 3
## How likely a path splits into two (a node with two doors), against going straight on or merging with its neighbour.
@export_range(0.0, 5.0, 0.1) var split_weight: float = 1.0
## How likely two paths merge into one node of the next level.
@export_range(0.0, 5.0, 0.1) var merge_weight: float = 0.6
## How likely a path just goes on to its own node of the next level.
@export_range(0.0, 5.0, 0.1) var straight_weight: float = 1.0

@export_group("Kinds")
## Chances of each perk kind against the others (a node picks among the kinds the rules still allow).
@export_range(0.0, 10.0, 0.1) var cauldron_weight: float = 1.0
@export_range(0.0, 10.0, 0.1) var campfire_weight: float = 1.0
@export_range(0.0, 10.0, 0.1) var altar_weight: float = 1.0
@export_range(0.0, 10.0, 0.1) var shop_weight: float = 1.0

@export_group("Miniboss")
## Miniboss rooms every map has.
@export_range(0, 3) var miniboss_count: int = 1
## Chance of one more miniboss room on top (rolled once).
@export_range(0.0, 1.0, 0.05) var miniboss_extra_chance: float = 0.25
## The levels a miniboss room may stand on (x = first, y = last; never beside the edge or the final room).
@export var miniboss_levels: Vector2i = Vector2i(3, 5)

@export_group("Rules")
## Every route passes a campfire within this many levels before the final room (the last middle levels).
@export_range(1, 5) var campfire_window: int = 2
## A route passes at most this many shops before the final room (the final room has its own shop).
@export_range(0, 5) var max_shops_per_route: int = 1
## The first level a shop may stand on: the levels before it never hold one (2 = no limit, the first middle level).
@export_range(2, 6) var shop_from_level: int = 2
## Two linked nodes never hold the same kind (the final room's shop counts; so do two minibosses).
@export var no_repeat_kind: bool = true
## Two nodes of one level never hold the same kind.
@export var siblings_differ: bool = true
## Seeds tried before a map is given up on (a failed seed derives the next one).
@export_range(1, 2000) var max_attempts: int = 300


## Bump when the generator's steps change (the order of its random draws, its rules): a saved run rebuilds its map from the
## seed, so a different generator must drop it, as a changed setting does.
const GENERATOR_VERSION: int = 3

## The shipped settings (the host and the save check load them from here).
const DEFAULT_PATH := "res://data/dungeon/map_generation_settings.tres"


## The row for [param level] (null when there are no rows).
func stage_for(level: int) -> MapStage:
	var best: MapStage = null
	var first: MapStage = null
	for stage: MapStage in stages:
		if stage == null:
			continue
		if first == null or stage.from_level < first.from_level:
			first = stage
		if stage.from_level <= level and (best == null or stage.from_level > best.from_level):
			best = stage
	return best if best != null else first


## Weight of a perk kind (0 for a kind that is not a perk; the miniboss is placed by its own rules, not by weight).
func weight_of(kind: MapNodeData.Kind) -> float:
	match kind:
		MapNodeData.Kind.CAULDRON:
			return cauldron_weight
		MapNodeData.Kind.CAMPFIRE:
			return campfire_weight
		MapNodeData.Kind.ALTAR:
			return altar_weight
		MapNodeData.Kind.SHOP:
			return shop_weight
	return 0.0


## What decides the generated graphs (a saved run stores it: the map only comes back the same while it matches).
func fingerprint() -> int:
	var parts: PackedStringArray = [str(GENERATOR_VERSION), str(max_width), str(levels), str(edge_doors), str(split_weight), str(merge_weight), str(straight_weight),
		str(cauldron_weight), str(campfire_weight), str(altar_weight), str(shop_weight), str(campfire_window),
		str(miniboss_count), str(miniboss_extra_chance), str(miniboss_levels),
		str(max_shops_per_route), str(shop_from_level), str(no_repeat_kind), str(siblings_differ), str(max_attempts)]
	for stage: MapStage in stages:
		if stage != null:
			parts.append("%d:%d-%d" % [stage.from_level, stage.nodes.x, stage.nodes.y])
	for node: MapNodeData in [edge, final]:
		if node != null:
			parts.append("%s:%d:%s" % [node.id, int(node.kind), node.room.resource_path if node.room != null else ""])
	return RoomSeed.fnv1a("|".join(parts)) & 0x7FFFFFFF
