class_name FightFitReport
extends RefCounted
## Fit report of the fight staging (SDD 9): for every enemy group of every room of the map (plus the abyss edge and the
## prologue rooms) which formation [method RoomWorld.plan_fight] picks, with the witch 3 m south of the group and at the
## room's spawn. Prints a table; asserts nothing (designer data). Not part of the test suites: see
## `tests/support/run_fight_fit_report.gd`, and `tests/integration/test_fight_fit_report.gd` for the smoke test.

const ROOM_WORLD: PackedScene = preload("res://features/dungeon/world/room_world.tscn")
const SETTINGS_PATH := "res://data/dungeon/dungeon_settings.tres"
const EXTRA_ROOMS: Dictionary = {
	"abyss_edge": "res://data/dungeon/unique_rooms/abyss_edge_room.tscn",
	"prologue": "res://data/dungeon/unique_rooms/prologue_room.tscn",
}
const SOUTH_OF_GROUP := 3.0


## Rows {node, enemy, enemy_count, boss, from_south_variant, from_spawn_variant} for the first [param limit] nodes
## (0 = all) of [param map], then the extra rooms. Needs a running SceneTree.
## [param run_seed] decides the stitched rooms (see [RoomSeed]).
static func run(map: DungeonMapData, limit: int = 0, with_extra: bool = true, run_seed: int = 1) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var count: int = 0
	for node: MapNodeData in map.nodes:
		if limit > 0 and count >= limit:
			break
		count += 1
		var next: Array[MapNodeData] = map.get_next_nodes(node.id)
		var built: RoomBuilder.Built = RoomBuilder.build(node, next.size(), run_seed) if node.recipe != null else null
		_visit(String(node.id), node.room, node, next, rows, built)
	if with_extra:
		for key: String in EXTRA_ROOMS:
			var fake := MapNodeData.new()
			fake.id = StringName(key)
			fake.kind = MapNodeData.Kind.COMBAT
			_visit(key, load(EXTRA_ROOMS[key]) as PackedScene, fake, [] as Array[MapNodeData], rows)
	return rows


## [param built]: the stitched room of a node with a recipe (then [param layout] is null).
static func _visit(label: String, layout: PackedScene, node: MapNodeData, next: Array[MapNodeData], rows: Array[Dictionary], built: RoomBuilder.Built = null) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var world: RoomWorld = ROOM_WORLD.instantiate() as RoomWorld
	world.preview_layout = null
	tree.root.add_child(world)
	if built != null:
		world.load_layout(built.layout, node, next, load(SETTINGS_PATH) as DungeonSettings, false)
	else:
		world.load_room(layout, node, next, load(SETTINGS_PATH) as DungeonSettings)
	var spawn: Vector3 = world.get_witch().global_position
	for enemy: WorldEnemy in world.get_enemies():
		var row: Dictionary = {"node": label, "enemy": String(enemy.name), "enemy_count": enemy.get_actors().size(),
				"boss": enemy.role == RoomRules.Role.BOSS}
		world.get_witch().global_position = Vector3(enemy.global_position.x, 0.0, enemy.global_position.z + SOUTH_OF_GROUP)
		row["from_south_variant"] = world.plan_fight(enemy).variant
		world.get_witch().global_position = spawn
		row["from_spawn_variant"] = world.plan_fight(enemy).variant
		rows.append(row)
	tree.root.remove_child(world)
	world.free()


static func variant_name(variant: int) -> String:
	return (FightFormation.Variant.keys() as Array)[variant]


## The table, one line per group, then the count of each variant for both starting points.
static func format(rows: Array[Dictionary]) -> String:
	var lines: Array[String] = ["%-16s %-22s %5s %5s  %-14s %-14s" % ["node", "enemy", "count", "boss", "from south", "from spawn"]]
	var south: Dictionary = {}
	var spawn: Dictionary = {}
	for r: Dictionary in rows:
		lines.append("%-16s %-22s %5d %5s  %-14s %-14s" % [r["node"], r["enemy"], r["enemy_count"], "yes" if r["boss"] else "",
				variant_name(r["from_south_variant"]), variant_name(r["from_spawn_variant"])])
		south[r["from_south_variant"]] = south.get(r["from_south_variant"], 0) + 1
		spawn[r["from_spawn_variant"]] = spawn.get(r["from_spawn_variant"], 0) + 1
	lines.append("")
	lines.append("groups: %d" % rows.size())
	for v: int in FightFormation.Variant.values():
		lines.append("%-14s from south %3d   from spawn %3d" % [variant_name(v), south.get(v, 0), spawn.get(v, 0)])
	return "\n".join(lines)
