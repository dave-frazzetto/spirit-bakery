class_name MapGenerator
extends RefCounted
## Builds the node graph of a dungeon map from a seed and [MapGenerationSettings] (PRD `generated-dungeon-map`). Node-free:
## it only makes [MapNodeData] and [DungeonMapData] resources. The layers come first (how many nodes each level has), then
## the links between neighbouring levels as a random "staircase" that never crosses itself, so a path may split into two
## doors and two paths may merge, then the kinds: a campfire is set where every route meets one before the final room,
## the miniboss rooms are placed (one, and by chance a second), and every other node rolls a perk under the settings'
## rules. There is no plain combat room: every node between the edge and the final room holds a perk or the miniboss.
## [MapCheck] proves the result; [MapBuilder] rerolls.

const LETTERS: String = "abcdefgh"
## A node whose kind is not decided yet.
const UNSET: int = -1

var _settings: MapGenerationSettings
var _rng := RandomNumberGenerator.new()
var _widths: Array[int] = []           # by level (index 0 unused)
var _edges: Array[Array] = []          # by level: the links from this level to the next, as Vector2i(from index, to index)
var _kinds: Array[Array] = []          # by level: the kind of each node
var _memo: Dictionary = {}
var _route_cache: Array[PackedInt32Array] = []


## The map of [param seed_value], or null when the seed gives no map that can hold the rules (the caller derives the next).
static func generate(seed_value: int, settings: MapGenerationSettings) -> DungeonMapData:
	if settings == null or settings.edge == null or settings.final == null or settings.stages.is_empty():
		return null
	var generator := MapGenerator.new()
	generator._settings = settings
	generator._rng.seed = seed_value
	return generator._run()


func _run() -> DungeonMapData:
	var last: int = _settings.levels
	_widths.resize(last + 1)
	_edges.resize(last + 1)
	_kinds.resize(last + 1)
	_widths[1] = 1
	_widths[last] = 1
	for level: int in range(2, last):
		_widths[level] = _roll_width(level)
	for level: int in range(1, last):
		var links: Array[Vector2i] = _link(_widths[level], _widths[level + 1], 2 if level > 1 else _settings.edge_doors)
		if links.is_empty():
			return null
		_edges[level] = links
	for level: int in range(1, last + 1):
		var row: Array = []
		row.resize(_widths[level])
		row.fill(UNSET)
		_kinds[level] = row
	_kinds[1][0] = _settings.edge.kind
	_kinds[last][0] = _settings.final.kind
	var cover: Dictionary = _pick_campfire_cover()
	if cover.is_empty() and _campfire_levels().size() > 0:
		return null
	for level: int in cover:
		_kinds[level][cover[level]] = MapNodeData.Kind.CAMPFIRE
	if not _place_minibosses():
		return null
	for level: int in range(2, last):
		if not _fill_level(level):
			return null
	return _assemble()


#region Layers and links
func _roll_width(level: int) -> int:
	if level == 2:
		return _settings.edge_doors
	var stage: MapStage = _settings.stage_for(level)
	var low: int = maxi(1, stage.nodes.x)
	var high: int = maxi(low, stage.nodes.y)
	var cap: int = mini(2 * _widths[level - 1], _settings.max_width)
	return _rng.randi_range(mini(low, cap), mini(high, cap))


## A non-crossing set of links from a level of [param a] nodes to the next of [param b] nodes: every node has at least one
## link in or out, a node has at most [param max_out] links out. Walks a staircase from the first node of each level to the
## last, choosing at every step between going on to the next node on both levels, splitting (a second door) or merging.
func _link(a: int, b: int, max_out: int) -> Array[Vector2i]:
	_memo.clear()
	var links: Array[Vector2i] = [Vector2i(0, 0)]
	var i: int = 0
	var j: int = 0
	var out_i: int = 1
	if not _can_finish(i, j, out_i, a, b, max_out):
		return [] as Array[Vector2i]
	while i < a - 1 or j < b - 1:
		var moves: Array[Dictionary] = []
		if j + 1 < b and out_i < max_out and _can_finish(i, j + 1, out_i + 1, a, b, max_out):
			moves.append({"i": i, "j": j + 1, "out": out_i + 1, "w": _settings.split_weight})
		if i + 1 < a and _can_finish(i + 1, j, 1, a, b, max_out):
			moves.append({"i": i + 1, "j": j, "out": 1, "w": _settings.merge_weight})
		if i + 1 < a and j + 1 < b and _can_finish(i + 1, j + 1, 1, a, b, max_out):
			moves.append({"i": i + 1, "j": j + 1, "out": 1, "w": _settings.straight_weight})
		var move: Dictionary = _pick(moves)
		i = move["i"]
		j = move["j"]
		out_i = move["out"]
		links.append(Vector2i(i, j))
	return links


func _can_finish(i: int, j: int, out_i: int, a: int, b: int, max_out: int) -> bool:
	if i == a - 1 and j == b - 1:
		return true
	var key: int = (i * 8 + j) * 4 + out_i
	if _memo.has(key):
		return _memo[key]
	var ok: bool = false
	if j + 1 < b and out_i < max_out and _can_finish(i, j + 1, out_i + 1, a, b, max_out):
		ok = true
	elif i + 1 < a and _can_finish(i + 1, j, 1, a, b, max_out):
		ok = true
	elif i + 1 < a and j + 1 < b and _can_finish(i + 1, j + 1, 1, a, b, max_out):
		ok = true
	_memo[key] = ok
	return ok


## A weighted pick among [param moves] (each has a "w" weight; all weights 0 = the first).
func _pick(moves: Array[Dictionary]) -> Dictionary:
	var total: float = 0.0
	for move: Dictionary in moves:
		total += maxf(move["w"], 0.0)
	if total <= 0.0:
		return moves[0]
	var roll: float = _rng.randf() * total
	for move: Dictionary in moves:
		roll -= maxf(move["w"], 0.0)
		if roll <= 0.0:
			return move
	return moves[moves.size() - 1]
#endregion


#region Kinds
## The middle levels a campfire must be found in (the last [member MapGenerationSettings.campfire_window] ones).
func _campfire_levels() -> Array[int]:
	var levels: Array[int] = []
	for level: int in range(maxi(2, _settings.levels - _settings.campfire_window), _settings.levels):
		levels.append(level)
	return levels


## Which node of each window level holds a campfire so that every route meets one (level -> node index), chosen at random
## among the sets that also keep the perk rules (no two linked, at most one per level). Empty when there is none.
func _pick_campfire_cover() -> Dictionary:
	var window: Array[int] = _campfire_levels()
	if window.is_empty():
		return {}
	var routes: Array[PackedInt32Array] = _routes()
	var options: Array[Dictionary] = []
	var counts: Array[int] = []
	for level: int in window:
		counts.append(_widths[level] + 1)       # a node, or none (the last choice)
	var combos: int = 1
	for c: int in counts:
		combos *= c
	for combo: int in combos:
		var choice: Dictionary = {}
		var rest: int = combo
		for k: int in window.size():
			var pick: int = rest % counts[k]
			rest /= counts[k]
			if pick < _widths[window[k]]:
				choice[window[k]] = pick
		if _covers(choice, routes) and _unlinked(choice):
			options.append(choice)
	if options.is_empty():
		return {}
	return options[_rng.randi_range(0, options.size() - 1)]


## Every route as the node index it passes on each level (index = level).
func _routes() -> Array[PackedInt32Array]:
	if _route_cache.is_empty():
		var start := PackedInt32Array()
		start.resize(_settings.levels + 1)
		start[1] = 0
		_walk(1, start, _route_cache)
	return _route_cache


func _walk(level: int, trail: PackedInt32Array, out: Array[PackedInt32Array]) -> void:
	if level == _settings.levels:
		out.append(trail.duplicate())
		return
	for link: Vector2i in _edges[level]:
		if link.x == trail[level]:
			var next_trail: PackedInt32Array = trail.duplicate()
			next_trail[level + 1] = link.y
			_walk(level + 1, next_trail, out)


func _covers(choice: Dictionary, routes: Array[PackedInt32Array]) -> bool:
	for route: PackedInt32Array in routes:
		var met: bool = false
		for level: int in choice:
			if route[level] == choice[level]:
				met = true
				break
		if not met:
			return false
	return true


## No two chosen campfires are linked.
func _unlinked(choice: Dictionary) -> bool:
	for level: int in choice:
		if choice.has(level + 1):
			for link: Vector2i in _edges[level]:
				if link.x == choice[level] and link.y == choice[level + 1]:
					return false
	return true


## The miniboss rooms: [member MapGenerationSettings.miniboss_count] of them, and by chance one more, on nodes of the
## allowed levels that no rule forbids (not beside another kind of their own, see [method _clear_of]). False when the
## first cannot be placed; a later one that finds no room is skipped.
func _place_minibosses() -> bool:
	var count: int = _settings.miniboss_count + (1 if _rng.randf() < _settings.miniboss_extra_chance else 0)
	var first: int = maxi(2, _settings.miniboss_levels.x)
	var last: int = mini(_settings.levels - 1, _settings.miniboss_levels.y)
	for n: int in count:
		var spots: Array[Vector2i] = []
		for level: int in range(first, last + 1):
			for index: int in _widths[level]:
				if _kinds[level][index] == UNSET and _clear_of(level, index, MapNodeData.Kind.MINIBOSS):
					spots.append(Vector2i(level, index))
		if spots.is_empty():
			return n >= _settings.miniboss_count
		var at: Vector2i = spots[_rng.randi_range(0, spots.size() - 1)]
		_kinds[at.x][at.y] = MapNodeData.Kind.MINIBOSS
	return true


## Fills the nodes of [param level] that have no kind yet. False when a node has no kind left that the rules allow.
func _fill_level(level: int) -> bool:
	for index: int in _widths[level]:
		if _kinds[level][index] != UNSET:
			continue
		var kind: int = _roll_kind(level, index)
		if kind == UNSET:
			return false
		_kinds[level][index] = kind
	return true


## The kinds this node may not hold: the ones its siblings and its linked neighbours hold (by the settings' rules), and
## the shop on the levels before [member MapGenerationSettings.shop_from_level] and once the route has passed its share.
func _forbidden(level: int, index: int) -> Dictionary:
	var forbidden: Dictionary = {}
	if _settings.siblings_differ:
		for other: int in _widths[level]:
			if other != index:
				forbidden[_kinds[level][other]] = true
	if _settings.no_repeat_kind:
		for link: Vector2i in _edges[level - 1]:
			if link.y == index:
				forbidden[_kinds[level - 1][link.x]] = true
		for link: Vector2i in _edges[level]:
			if link.x == index:
				forbidden[_kinds[level + 1][link.y]] = true
	if level < _settings.shop_from_level or _shops_before(level, index) >= _settings.max_shops_per_route:
		forbidden[MapNodeData.Kind.SHOP] = true
	return forbidden


## True when [param kind] may stand at this node under the sibling and neighbour rules.
func _clear_of(level: int, index: int, kind: int) -> bool:
	return not _forbidden(level, index).has(kind)


## A perk kind the rules still allow at this node, by weight; UNSET when none is left (the map is rerolled).
func _roll_kind(level: int, index: int) -> int:
	var forbidden: Dictionary = _forbidden(level, index)
	var moves: Array[Dictionary] = []
	for kind: MapNodeData.Kind in [MapNodeData.Kind.CAULDRON, MapNodeData.Kind.CAMPFIRE, MapNodeData.Kind.ALTAR, MapNodeData.Kind.SHOP]:
		if not forbidden.has(kind) and _settings.weight_of(kind) > 0.0:
			moves.append({"kind": kind, "w": _settings.weight_of(kind)})
	if moves.is_empty():
		return UNSET
	return _pick(moves)["kind"]


## The most shops any route has passed (middle levels) when it reaches this node.
func _shops_before(level: int, index: int) -> int:
	var most: int = 0
	for route: PackedInt32Array in _routes():
		if route[level] != index:
			continue
		var shops: int = 0
		for l: int in range(2, level):
			if _kinds[l][route[l]] == MapNodeData.Kind.SHOP:
				shops += 1
		most = maxi(most, shops)
	return most
#endregion


#region Assembly
func _assemble() -> DungeonMapData:
	var map := DungeonMapData.new()
	map.display_name = _settings.display_name
	map.reward_pool = _settings.reward_pool
	var nodes: Array[Array] = []
	nodes.resize(_settings.levels + 1)
	for level: int in range(1, _settings.levels + 1):
		var row: Array = []
		for index: int in _widths[level]:
			var node: MapNodeData = _node_for(level, index)
			node.map_position = _position(level, index)
			row.append(node)
			map.nodes.append(node)
		nodes[level] = row
	for level: int in range(1, _settings.levels):
		for link: Vector2i in _edges[level]:
			(nodes[level][link.x] as MapNodeData).next.append((nodes[level + 1][link.y] as MapNodeData).id)
	map.compute_levels()
	return map


func _node_for(level: int, index: int) -> MapNodeData:
	if level == 1:
		return _copy(_settings.edge)
	if level == _settings.levels:
		return _copy(_settings.final)
	var node := MapNodeData.new()
	var kind: MapNodeData.Kind = _kinds[level][index]
	node.kind = kind
	node.id = StringName("n%d%s_%s" % [level - 1, LETTERS[index], MapNodeData.kind_name(kind)])
	node.recipe = _settings.miniboss_recipe if kind == MapNodeData.Kind.MINIBOSS else _settings.perk_recipe
	return node


## A node of the settings' ends copied for this map (a shared Resource is never changed at runtime).
func _copy(template: MapNodeData) -> MapNodeData:
	var node := MapNodeData.new()
	node.id = template.id
	node.kind = template.kind
	node.is_final = template.is_final
	node.room = template.room
	node.recipe = template.recipe
	return node


## Centre of a node icon in the overview map: levels in even columns, the nodes of a level spread down the middle.
func _position(level: int, index: int) -> Vector2:
	var area: Vector2 = DungeonMapData.AREA
	var margin: float = 80.0
	var x: float = margin + (area.x - 2.0 * margin) * float(level - 1) / float(_settings.levels - 1)
	var y: float = area.y * float(index + 1) / float(_widths[level] + 1)
	return Vector2(x, y)
#endregion
