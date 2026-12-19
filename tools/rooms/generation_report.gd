extends SceneTree
## What the generation table (data/dungeon/generation_settings.tres) actually produces: for every node of the map with a
## recipe, plans [seeds] rooms from random run seeds and prints the averages. Use it after changing a row.
##   godot --headless --path . -s tools/rooms/generation_report.gd -- [seeds=200] [map=res://data/dungeon/abyss_map.tscn]
## Columns: lvl = map level, kind, fights (guards of all doors count as one), spots = gathering spots standing (the always-kept
## ones included), wells = share of rooms with a well, sect = sections, props = cosmetic props, tries = average attempts
## (1.0 = the first seed always passes), fail = rooms no attempt could build.


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var seeds: int = int(args[0]) if args.size() > 0 else 200
	var map_path: String = args[1] if args.size() > 1 else "res://data/dungeon/abyss_map.tscn"
	var map: DungeonMapData = DungeonLayout.build(load(map_path) as PackedScene)
	if map == null:
		printerr("cannot load the map %s" % map_path)
		quit(2)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	print("%-14s %3s %-8s %6s %6s %6s %5s %6s %6s %5s" % ["node", "lvl", "kind", "fights", "spots", "wells", "sect", "props", "tries", "fail"])
	for node: MapNodeData in map.nodes:
		if node.recipe == null:
			continue
		var doors: int = map.get_next_nodes(node.id).size()
		var built: int = 0
		var failed: int = 0
		var fights: float = 0.0
		var spots: float = 0.0
		var wells: float = 0.0
		var sections: float = 0.0
		var props: float = 0.0
		var tries: float = 0.0
		for i: int in seeds:
			var planned: RoomPlanner.Planned = RoomPlanner.plan(node, doors, rng.randi())
			if planned == null:
				failed += 1
				continue
			var plan: RoomPlan = planned.plan
			built += 1
			fights += plan.fights
			spots += plan.kept_spots.size()
			wells += 1.0 if plan.well != Vector2i(-1, -1) else 0.0
			sections += plan.placed.size()
			props += plan.cosmetics.size()
			tries += planned.attempts
		var n: float = maxf(built, 1)
		print("%-14s %3d %-8s %6.2f %6.2f %5.0f%% %5.1f %6.1f %6.2f %5d" % [node.id, node.level,
				MapNodeData.Kind.keys()[node.kind].to_lower(), fights / n, spots / n, wells / n * 100.0, sections / n, props / n,
				tries / n, failed])
	quit(0)
