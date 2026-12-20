extends SceneTree
## What the map generation settings (data/dungeon/map_generation_settings.tres) actually produce: builds [maps] maps from
## run seeds 1.. and prints the averages. Use it after changing a row or a rule.
##   godot --headless --path . -s tools/rooms/map_report.gd -- [maps=500]
## tries = average attempts (1.0 = the first seed always passes), fail = run seeds no attempt could build, routes = routes
## per map, width = nodes per level (average), perks = perk nodes per route (final room not counted), then the share of
## routes that pass each kind and of all middle nodes that are a perk.

const SETTINGS_PATH := "res://data/dungeon/map_generation_settings.tres"


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var maps: int = int(args[0]) if args.size() > 0 else 500
	var s: MapGenerationSettings = load(SETTINGS_PATH) as MapGenerationSettings
	var built: int = 0
	var failed: int = 0
	var tries: int = 0
	var routes: int = 0
	var width: Dictionary = {}
	var perks_per_route: float = 0.0
	var route_count: int = 0
	var kind_routes: Dictionary = {}
	var middle: int = 0
	var minibosses: int = 0
	var splits: int = 0
	var merges: int = 0
	for run_seed: int in range(1, maps + 1):
		var b: MapBuilder.Built = MapBuilder.build(s, run_seed)
		if b == null:
			failed += 1
			continue
		built += 1
		tries += b.attempts
		var incoming: Dictionary = {}
		for node: MapNodeData in b.map.nodes:
			width[node.level] = int(width.get(node.level, 0)) + 1
			if node.next.size() == 2:
				splits += 1
			for id: StringName in node.next:
				incoming[id] = int(incoming.get(id, 0)) + 1
			if node.level >= 2 and not node.is_final:
				middle += 1
				if node.kind == MapNodeData.Kind.MINIBOSS:
					minibosses += 1
		for id: StringName in incoming:
			if incoming[id] > 1 and not b.map.get_node_data(id).is_final:
				merges += 1
		var paths: Array[Array] = b.map.enumerate_paths()
		routes += paths.size()
		for route: Array in paths:
			route_count += 1
			var seen: Dictionary = {}
			var perks: int = 0
			for node: MapNodeData in route:
				if node.level >= 2 and not node.is_final:
					perks += 1
					seen[node.kind] = true
			perks_per_route += perks
			for kind: int in seen:
				kind_routes[kind] = int(kind_routes.get(kind, 0)) + 1
	var n: float = maxf(1.0, built)
	print("maps=%d built=%d fail=%d tries=%.2f routes/map=%.1f splits/map=%.1f merges/map=%.1f" % [maps, built, failed, tries / n, routes / n, splits / n, merges / n])
	var widths: PackedStringArray = []
	for level: int in range(1, s.levels + 1):
		widths.append("L%d=%.2f" % [level, width.get(level, 0) / n])
	print("width: %s" % "  ".join(widths))
	print("rooms per route %.2f, minibosses per map %.2f (%.0f%% of the middle nodes)" % [perks_per_route / maxf(1.0, route_count), minibosses / n, 100.0 * minibosses / maxf(1.0, middle)])
	for kind: int in [MapNodeData.Kind.CAULDRON, MapNodeData.Kind.CAMPFIRE, MapNodeData.Kind.ALTAR, MapNodeData.Kind.SHOP, MapNodeData.Kind.MINIBOSS]:
		print("routes passing a %-8s %.0f%%" % [MapNodeData.kind_name(kind), 100.0 * kind_routes.get(kind, 0) / maxf(1.0, route_count)])
	quit(0)
