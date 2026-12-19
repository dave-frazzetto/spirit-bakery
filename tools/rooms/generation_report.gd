extends SceneTree
## What the generation table (data/dungeon/generation_settings.tres) actually produces: for every node of the map with a
## recipe, plans [seeds] rooms from random run seeds and prints the averages. Use it after changing a row.
##   godot --headless --path . -s tools/rooms/generation_report.gd -- [seeds=20] [maps=10]
## Rooms are planned for [seeds] random room seeds on each node of [maps] generated maps (run seeds 1..maps) and grouped by map
## level and kind. Columns: lvl = map level, kind, fights (guards of all doors count as one), spots = gathering spots standing (the always-kept
## ones included), wells = share of rooms with a well, sect = sections, props = cosmetic props, tries = average attempts
## (1.0 = the first seed always passes), fail = rooms no attempt could build.


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var seeds: int = int(args[0]) if args.size() > 0 else 20
	var maps: int = int(args[1]) if args.size() > 1 else 10
	var map_settings: MapGenerationSettings = load(MapGenerationSettings.DEFAULT_PATH) as MapGenerationSettings
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	# "level kind" -> sums
	var rows: Dictionary = {}
	var order: Array[String] = []
	for map_seed: int in range(1, maps + 1):
		var built_map: MapBuilder.Built = MapBuilder.build(map_settings, map_seed)
		if built_map == null:
			printerr("no map for seed %d" % map_seed)
			continue
		var map: DungeonMapData = built_map.map
		for node: MapNodeData in map.nodes:
			if node.recipe == null:
				continue
			var key: String = "%d %s%s" % [node.level, MapNodeData.kind_name(node.kind), " (final)" if node.is_final else ""]
			if not rows.has(key):
				rows[key] = {"built": 0, "failed": 0, "fights": 0.0, "spots": 0.0, "wells": 0.0, "sections": 0.0, "props": 0.0, "tries": 0.0}
				order.append(key)
			var row: Dictionary = rows[key]
			var doors: int = map.get_next_nodes(node.id).size()
			for i: int in seeds:
				var planned: RoomPlanner.Planned = RoomPlanner.plan(node, doors, rng.randi())
				if planned == null:
					row["failed"] += 1
					continue
				var plan: RoomPlan = planned.plan
				row["built"] += 1
				row["fights"] += plan.fights
				row["spots"] += plan.kept_spots.size()
				row["wells"] += 1.0 if plan.well != Vector2i(-1, -1) else 0.0
				row["sections"] += plan.placed.size()
				row["props"] += plan.cosmetics.size()
				row["tries"] += planned.attempts
	order.sort()
	print("%-16s %6s %6s %6s %5s %6s %6s %5s" % ["lvl kind", "fights", "spots", "wells", "sect", "props", "tries", "fail"])
	for key: String in order:
		var row: Dictionary = rows[key]
		var n: float = maxf(float(row["built"]), 1.0)
		print("%-16s %6.2f %6.2f %5.0f%% %5.1f %6.1f %6.2f %5d" % [key, row["fights"] / n, row["spots"] / n, row["wells"] / n * 100.0,
				row["sections"] / n, row["props"] / n, row["tries"] / n, row["failed"]])
	quit(0)
