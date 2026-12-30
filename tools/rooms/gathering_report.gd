extends SceneTree
## What the gathering spots of the dungeon give, with every spot emptied: per map level and per full run, by rarity.
##   godot --headless --path . -s tools/rooms/gathering_report.gd -- [runs=300]
## Each run seed builds its map and walks one random way to the final room. Use it after changing `gather_spots`,
## `gather_total`, `spot_uses` (data/dungeon/generation_settings.tres) or the rarity rows (ingredient_drop_settings.tres).
## Columns: rooms, spots (the well not counted), uses (1x / 2x / 3x: share of the spots), units = ingredients per room, then by rarity,
## off way = share of the spots besides the entrance's and the feature's that stand off the way to the doors,
## end = share of those in dead-end chambers, near = metres from a spot to its nearest neighbour (average), short = rooms
## whose places cannot hold their total and the units they miss, tries = seeds a room took. The first room's
## recipe supply is a line of its own. Substance comes from fights and is not counted. Ends with "done".


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var runs: int = int(args[0]) if args.size() > 0 else 300
	var map_settings: MapGenerationSettings = load(MapGenerationSettings.DEFAULT_PATH) as MapGenerationSettings
	var drops: IngredientDropSettings = IngredientDropSettings.load_default()
	var rows: Dictionary[int, Dictionary] = {}
	var all: Dictionary = _row()
	var rng := RandomNumberGenerator.new()
	for run_seed: int in range(1, runs + 1):
		var built: MapBuilder.Built = MapBuilder.build(map_settings, run_seed)
		if built == null:
			printerr("no map for seed %d" % run_seed)
			continue
		rng.seed = run_seed
		var node: MapNodeData = built.map.nodes[0]
		while node != null:
			var next: Array[MapNodeData] = built.map.get_next_nodes(node.id)
			if node.recipe != null:
				var planned: RoomPlanner.Planned = RoomPlanner.plan(node, next.size(), run_seed)
				if planned == null:
					printerr("no room for %s, seed %d" % [node.id, run_seed])
				else:
					if not rows.has(node.level):
						rows[node.level] = _row()
					for row: Dictionary in [rows[node.level], all]:
						_count(row, planned, drops, hash([run_seed, String(node.id)]))
			node = next[rng.randi_range(0, next.size() - 1)] if not next.is_empty() else null
	print("lvl   rooms spots   1x / 2x / 3x   units  common uncom.  rare  leg.  off way  end   near  short     tries")
	var levels: Array[int] = rows.keys()
	levels.sort()
	for level: int in levels:
		_print_row(str(level), rows[level], float(rows[level]["rooms"]))
	_print_row("all", all, float(all["rooms"]))
	var each: PackedStringArray = []
	for rarity: int in IngredientData.Rarity.values():
		each.append("%.1f" % (all["rarity"].get(rarity, 0) / float(runs)))
	print("a full run: %.1f rooms, %.1f units, by rarity %s" % [all["rooms"] / float(runs), all["units"] / float(runs), " / ".join(each)])
	print("done")
	quit(0)


static func _row() -> Dictionary:
	return {"rooms": 0, "spots": 0, "uses": {}, "units": 0, "rarity": {}, "picked": 0, "off": 0, "end": 0, "near": 0.0,
			"short": 0, "missing": 0, "tries": 0}


static func _count(row: Dictionary, planned: RoomPlanner.Planned, drops: IngredientDropSettings, seed_value: int) -> void:
	var plan: RoomPlan = planned.plan
	var off_way: Array[int] = GatherPlanner.detours(plan)
	row["rooms"] += 1
	row["tries"] += planned.attempts
	row["short"] += 1 if plan.gather_shortfall() > 0 else 0
	row["missing"] += plan.gather_shortfall()
	for key: Vector2i in plan.spot_uses:
		var uses: int = plan.spot_uses[key]
		row["spots"] += 1
		row["uses"][uses] = row["uses"].get(uses, 0) + 1
		for part: IngredientAmount in IngredientDrops.roll_spot(drops, plan.level, IngredientDrops.spot_seed(seed_value, str(key)), uses):
			row["units"] += part.amount
			row["rarity"][part.ingredient.rarity] = row["rarity"].get(part.ingredient.rarity, 0) + part.amount
		var nearest: float = INF
		for other: Vector2i in plan.spot_uses:
			if other != key:
				nearest = minf(nearest, plan.spot_position(key).distance_to(plan.spot_position(other)))
		row["near"] += nearest if nearest < INF else 0.0
		var info: SectionInfo = plan.placed[key.x].info
		if not info.has_role("entry") and not info.spots[key.y].always:
			row["picked"] += 1
			row["off"] += 1 if off_way[key.x] > 0 else 0
			row["end"] += 1 if info.has_role("chamber") else 0


static func _print_row(label: String, row: Dictionary, rooms: float) -> void:
	var spots: float = maxf(row["spots"], 1.0)
	var picked: float = maxf(row["picked"], 1.0)
	var rarity: Array[float] = []
	for value: int in IngredientData.Rarity.values():
		rarity.append(row["rarity"].get(value, 0) / rooms)
	print("%-4s %6d %5.2f %4.0f%% %4.0f%% %4.0f%% %7.2f %7.2f %5.2f %5.2f %5.2f %7.0f%% %3.0f%% %6.1f %5.1f%% (%d) %6.3f" % [label, row["rooms"],
			row["spots"] / rooms, row["uses"].get(1, 0) / spots * 100.0, row["uses"].get(2, 0) / spots * 100.0,
			row["uses"].get(3, 0) / spots * 100.0, row["units"] / rooms, rarity[0], rarity[1], rarity[2], rarity[3],
			row["off"] / picked * 100.0, row["end"] / picked * 100.0, row["near"] / spots, row["short"] / rooms * 100.0, row["missing"],
			row["tries"] / rooms])
