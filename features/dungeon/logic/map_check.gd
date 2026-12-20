class_name MapCheck
extends RefCounted
## Proves a dungeon map before it is played (PRD `generated-dungeon-map`): the shape of the layers and every rule of
## [MapGenerationSettings] along every route. Node-free, so the generator, the tests and the report tool share it.


## Human readable problems of [param map] (empty when it may be played).
static func validate(map: DungeonMapData, settings: MapGenerationSettings) -> PackedStringArray:
	var problems := PackedStringArray()
	if map == null or settings == null:
		problems.append("no map or no settings")
		return problems
	problems.append_array(map.validate(true))
	if not problems.is_empty():
		return problems
	var starts: Array[MapNodeData] = map.get_start_nodes()
	if starts.size() != 1 or starts[0].level != 1:
		problems.append("the map must have exactly one start, at level 1")
	var levels: int = settings.levels
	var width: Dictionary = {}
	for node: MapNodeData in map.nodes:
		width[node.level] = int(width.get(node.level, 0)) + 1
		if node.level < 1 or node.level > levels:
			problems.append("node '%s' is at level %d, outside 1..%d" % [node.id, node.level, levels])
		if node.is_final != (node.level == levels):
			problems.append("node '%s': only the last level holds the final room" % node.id)
		if node.next.size() > 2:
			problems.append("node '%s' has %d doors (at most 2)" % [node.id, node.next.size()])
		if node.level == 1 and node.next.size() != settings.edge_doors:
			problems.append("the edge must have %d doors" % settings.edge_doors)
	problems.append_array(_check_kinds(map, settings))
	for level: int in width:
		if int(width[level]) > settings.max_width:
			problems.append("level %d has %d nodes (at most %d)" % [level, int(width[level]), settings.max_width])
	if int(width.get(levels, 0)) != 1:
		problems.append("the last level must hold only the final room")
	var routes: Array[Array] = map.enumerate_paths()
	if routes.is_empty():
		problems.append("the map has no route")
	for route: Array in routes:
		problems.append_array(_check_route(route, settings))
	if settings.siblings_differ:
		problems.append_array(_check_siblings(map))
	if settings.no_repeat_kind:
		problems.append_array(_check_links(map))
	return _unique(problems)


## Only the first node is a START; every node between it and the final room is a perk or the miniboss, and the miniboss rooms are the right number, on allowed levels.
static func _check_kinds(map: DungeonMapData, settings: MapGenerationSettings) -> PackedStringArray:
	var problems := PackedStringArray()
	var minibosses: int = 0
	for node: MapNodeData in map.nodes:
		var middle: bool = node.level >= 2 and node.level < settings.levels
		if node.kind == MapNodeData.Kind.START and node.level != 1:
			problems.append("'%s' is a start node on level %d: only the edge of the abyss starts a run" % [node.id, node.level])
		if node.kind == MapNodeData.Kind.SHOP and middle and node.level < settings.shop_from_level:
			problems.append("shop '%s' stands on level %d, before level %d" % [node.id, node.level, settings.shop_from_level])
		if node.kind == MapNodeData.Kind.MINIBOSS:
			minibosses += 1
			if not middle or node.level < settings.miniboss_levels.x or node.level > settings.miniboss_levels.y:
				problems.append("miniboss '%s' stands on level %d, outside %d..%d" % [node.id, node.level, settings.miniboss_levels.x, settings.miniboss_levels.y])
	var most: int = settings.miniboss_count + (1 if settings.miniboss_extra_chance > 0.0 else 0)
	if minibosses < settings.miniboss_count or minibosses > most:
		problems.append("the map has %d miniboss rooms, want %d to %d" % [minibosses, settings.miniboss_count, most])
	return problems


static func _check_route(route: Array, settings: MapGenerationSettings) -> PackedStringArray:
	var problems := PackedStringArray()
	var label: String = ">".join(route.map(func(n: MapNodeData) -> String: return String(n.id)))
	if route.size() != settings.levels:
		problems.append("route %s has %d stops, not %d" % [label, route.size(), settings.levels])
		return problems
	var shops: int = 0
	var campfire: bool = false
	var first_window: int = maxi(2, settings.levels - settings.campfire_window)
	for node: MapNodeData in route:
		if node.level >= 2 and node.level < settings.levels and node.kind == MapNodeData.Kind.SHOP:
			shops += 1
		if node.level >= first_window and node.level < settings.levels and node.kind == MapNodeData.Kind.CAMPFIRE:
			campfire = true
	if shops > settings.max_shops_per_route:
		problems.append("route %s passes %d shops (at most %d)" % [label, shops, settings.max_shops_per_route])
	if not campfire:
		problems.append("route %s has no campfire in its last %d levels before the final room" % [label, settings.campfire_window])
	return problems


static func _check_siblings(map: DungeonMapData) -> PackedStringArray:
	var problems := PackedStringArray()
	var seen: Dictionary = {}
	for node: MapNodeData in map.nodes:
		if node.is_final:
			continue
		var key: String = "%d:%d" % [node.level, int(node.kind)]
		if seen.has(key):
			problems.append("level %d holds two %s nodes" % [node.level, MapNodeData.kind_name(node.kind)])
		seen[key] = true
	return problems


static func _check_links(map: DungeonMapData) -> PackedStringArray:
	var problems := PackedStringArray()
	for node: MapNodeData in map.nodes:
		for target: MapNodeData in map.get_next_nodes(node.id):
			if target.kind == node.kind:
				problems.append("'%s' leads straight into another %s ('%s')" % [node.id, MapNodeData.kind_name(node.kind), target.id])
	return problems


static func _unique(problems: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for p: String in problems:
		if not out.has(p):
			out.append(p)
	return out
