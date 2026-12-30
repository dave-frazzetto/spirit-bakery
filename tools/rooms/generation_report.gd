extends SceneTree
## What the generation table (data/dungeon/generation_settings.tres) actually produces: for every node of the map with a
## recipe, plans [seeds] rooms from random run seeds and prints the averages. Use it after changing a row.
##   godot --headless --path . -s tools/rooms/generation_report.gd -- [seeds=20] [maps=10]
## Rooms are planned for [seeds] random room seeds on each node of [maps] generated maps (run seeds 1..maps) and grouped by map
## level, kind and number of doors. Columns: lvl = map level, kind, fights (guards of all doors count as one), spots = gathering spots standing (the well not
## counted; what they give: `gathering_report.gd`), wells = share of rooms with a well, sect = sections, props = cosmetic props, tries = average attempts
## (1.0 = the first seed always passes), max = most attempts, fail = rooms no attempt could build, diff = share of rooms whose
## layout (sections and places) no other room of the row has, S / W / E = the side the door rooms are entered from,
## bad = doors that do not face the camera (always 0). Then one line per walk-in find: the share of rooms of its depths it fits in
## (were it chosen) and the share it stands in. Ends with a "done:" line: a run without it did not finish.


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var seeds: int = int(args[0]) if args.size() > 0 else 20
	var maps: int = int(args[1]) if args.size() > 1 else 10
	var map_settings: MapGenerationSettings = load(MapGenerationSettings.DEFAULT_PATH) as MapGenerationSettings
	var library: FindLibrary = FindLibrary.load_default()
	# Per walk-in find: [rooms of its depths, rooms it fits in (were it chosen), rooms that got it].
	var finds: Dictionary[StringName, Array] = {}
	for find: FindData in library.finds:
		finds[find.id] = [0, 0, 0]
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
			var doors: int = map.get_next_nodes(node.id).size()
			var key: String = "%d %s %s" % [node.level, MapNodeData.kind_name(node.kind), "final" if node.is_final else "%dd" % doors]
			if not rows.has(key):
				rows[key] = {"built": 0, "failed": 0, "fights": 0.0, "spots": 0.0, "wells": 0.0, "sections": 0.0, "props": 0.0, "tries": 0.0,
						"max": 0, "layouts": {}, "ways": {}, "bad": 0}
				order.append(key)
			var row: Dictionary = rows[key]
			for i: int in seeds:
				var planned: RoomPlanner.Planned = RoomPlanner.plan(node, doors, rng.randi())
				if planned == null:
					row["failed"] += 1
					continue
				var plan: RoomPlan = planned.plan
				if plan.find != null:
					finds[plan.find.find.id][2] += 1
				for find: FindData in library.finds:
					if not plan.final and find.fits_level(plan.level):
						finds[find.id][0] += 1
						if FindPicker.place(plan, find, FindPicker.candidate_spots(plan), library, node.recipe) != null:
							finds[find.id][1] += 1
				row["built"] += 1
				row["fights"] += plan.fights
				row["spots"] += plan.spot_uses.size()
				row["wells"] += 1.0 if plan.well != Vector2i(-1, -1) else 0.0
				row["sections"] += plan.placed.size()
				row["props"] += plan.cosmetics.size()
				row["tries"] += planned.attempts
				row["max"] = maxi(int(row["max"]), planned.attempts)
				var layout: PackedStringArray = []
				for p: RoomPlan.Placed in plan.placed:
					layout.append("%s@%s" % [p.info.id, p.offset])
					for door: SectionInfo.Door in p.info.doors:
						var way: int = p.info.sockets[0].dir
						row["ways"][way] = int(row["ways"].get(way, 0)) + 1
						row["bad"] += 0 if door.faces_camera() else 1
				var signature: String = ",".join(layout)
				row["layouts"][signature] = int(row["layouts"].get(signature, 0)) + 1
	order.sort()
	print("%-18s %6s %6s %6s %5s %6s %6s %4s %5s %5s %17s %4s" % ["lvl kind doors", "fights", "spots", "wells", "sect", "props", "tries",
			"max", "fail", "diff", "S / W / E", "bad"])
	var built_total: int = 0
	var failed_total: int = 0
	var bad_total: int = 0
	for key: String in order:
		var row: Dictionary = rows[key]
		var n: float = maxf(float(row["built"]), 1.0)
		var single: int = (row["layouts"] as Dictionary).values().count(1)
		var ways: Dictionary = row["ways"]
		var by_side: String = "%d / %d / %d" % [ways.get(SectionInfo.Dir.SOUTH, 0), ways.get(SectionInfo.Dir.WEST, 0), ways.get(SectionInfo.Dir.EAST, 0)]
		print("%-18s %6.2f %6.2f %5.0f%% %5.1f %6.1f %6.2f %4d %5d %4.0f%% %17s %4d" % [key, row["fights"] / n, row["spots"] / n,
				row["wells"] / n * 100.0, row["sections"] / n, row["props"] / n, row["tries"] / n, row["max"], row["failed"],
				single / n * 100.0, by_side, row["bad"]])
		built_total += int(row["built"])
		failed_total += int(row["failed"])
		bad_total += int(row["bad"])
	for id: StringName in finds:
		var of: float = maxf(float(finds[id][0]), 1.0)
		print("find %-12s of %5d rooms of its depths: fits %3.0f%%, stands in %3.0f%%" % [id, finds[id][0],
				finds[id][1] / of * 100.0, finds[id][2] / of * 100.0])
	print("done: %d rooms built, %d failed, %d doors not facing the camera" % [built_total, failed_total, bad_total])
	quit(0)
