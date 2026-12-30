class_name RoomGenerator
extends RefCounted
## Stitches a room from sections (ADR room-interiors-are-stitched-from-socketed-sections-by-a-seeded-recipe). Node-free:
## it works on [SectionInfo] data and returns a [RoomPlan], or null when this seed found no layout (the caller rerolls).
##
## The room is the entry section plus legs. A leg starts at a free socket, runs through connector sections (corridors,
## corners, hubs) and ends in a terminal: an exit door bay, the feature chamber of a perk room, the boss hall of the
## final room (the only room that may hold a boss section), the den of a miniboss room (the only room that may hold a
## den section), or a dead-end chamber. The feature chamber of a shop is one of the shopkeeper's own (tag `shop`), which no
## other room gets.
## Sections join where a socket meets one facing the other way with the same width; a section that would overlap a
## placed one is skipped. Then the fights, doors, encounters, gathering spots and the well are decided.

const CONNECTORS: PackedStringArray = ["corridor", "corner"]
const HUBS: PackedStringArray = ["hub"]

var _recipe: RoomRecipe
var _settings: GenerationSettings
var _stage: RoomStage
var _infos: Array[SectionInfo] = []
var _rng := RandomNumberGenerator.new()
var _plan: RoomPlan


## [param door_count]: links of the node (one exit door each); [param perk]: the node promises a feature.
## [param kind]: the node's [enum MapNodeData.Kind] (which scenario of the [GenerationSettings] rules the room); a
## MINIBOSS node's way also ends in a den with one hard extra fight.
## [param final]: the final room: its way ends in the boss hall and it follows the settings' final table.
static func generate(seed_value: int, level: int, door_count: int, perk: bool, recipe: RoomRecipe, kind: int,
		final: bool = false) -> RoomPlan:
	if recipe == null or recipe.library == null:
		return null
	var generator := RoomGenerator.new()
	return generator._run(seed_value, level, door_count, perk, recipe, kind, final)


func _run(seed_value: int, level: int, door_count: int, perk: bool, recipe: RoomRecipe, kind: int, final: bool) -> RoomPlan:
	_recipe = recipe
	_settings = recipe.settings
	_stage = recipe.stage_for(kind, level, final)
	if _settings == null or _stage == null:
		push_error("RoomGenerator: the recipe '%s' has no generation settings for room kind %d" % [recipe.display_name, kind])
		return null
	_infos = []
	for info: SectionInfo in recipe.library.get_infos():
		# Only the final room may hold a boss section: every other room never even sees one.
		if info.has_role("boss") and not final:
			continue
		# Only a miniboss room may hold a den section.
		if info.has_role("miniboss") and kind != MapNodeData.Kind.MINIBOSS:
			continue
		# A shop takes only the shopkeeper's chambers, and no other room takes them.
		if info.has_role("feature") and info.is_shop() != (kind == MapNodeData.Kind.SHOP):
			continue
		if level >= info.min_level and level <= info.max_level:
			_infos.append(info)
	_rng.seed = seed_value
	_plan = RoomPlan.new()
	_plan.seed_value = seed_value
	_plan.level = level
	_plan.perk = perk
	_plan.final = final
	_plan.den = kind == MapNodeData.Kind.MINIBOSS
	_plan.door_count = door_count
	_plan.kind = kind
	_plan.fights = maxi(RoomStage.roll(_stage.fights, _rng), 1)
	_plan.cosmetic_density = _stage.cosmetic_density
	var entries: Array[SectionInfo] = []
	for info: SectionInfo in _infos:
		if info.has_role("entry"):
			entries.append(info)
	if entries.is_empty():
		return null
	var entry: SectionInfo = _pick_weighted(entries)
	_add(entry, Vector2.ZERO, -1, -1)
	_plan.spawn = entry.spawn
	var legs: Array[Dictionary] = []
	if perk:
		legs.append({"kind": "feature", "connectors": _range(_stage.feature_connectors), "blocker": _rng.randf() < _stage.blocker_chance})
	if _plan.den:
		legs.append({"kind": "miniboss", "connectors": _range(_stage.feature_connectors), "blocker": _rng.randf() < _stage.blocker_chance})
	if final:
		legs.append({"kind": "boss", "connectors": _range(_stage.feature_connectors), "blocker": _rng.randf() < _stage.blocker_chance})
	for i: int in door_count:
		legs.append({"kind": "door", "connectors": _range(_stage.door_connectors), "blocker": _rng.randf() < _stage.exit_blocker_chance})
	for i: int in _range(_stage.extra_legs):
		legs.append({"kind": "chamber", "connectors": _rng.randi_range(0, 2), "blocker": false})
	for index: int in legs.size():
		if not _build_leg(legs[index], index, legs.size() - index - 1):
			return null
	var needed: int = maxi(_plan.fights - 1, 0)
	var topped: int = 0
	while _optional_capacity() < needed and topped < 8:
		topped += 1
		var extra: Dictionary = {"kind": "chamber", "connectors": _rng.randi_range(0, 2), "blocker": false}
		legs.append(extra)
		if not _build_leg(extra, legs.size() - 1, 0):
			legs.pop_back()
	if _optional_capacity() < needed:
		return null
	_plan.legs = legs
	_decide(legs, needed)
	return _plan


#region Legs
func _build_leg(spec: Dictionary, leg: int, remaining_after: int) -> bool:
	for attempt: int in _settings.leg_attempts:
		var mark: int = _plan.placed.size()
		var saved: Array = _snapshot(mark)
		if _try_leg(spec, leg, remaining_after):
			return true
		_rollback(mark, saved)
	return false


func _try_leg(spec: Dictionary, leg: int, remaining_after: int) -> bool:
	var starts: Array[Vector2i] = _open_starts()
	if starts.is_empty():
		return false
	var cur: Vector2i = starts[_rng.randi_range(0, starts.size() - 1)]
	var kind: String = spec["kind"]
	var count: int = spec["connectors"]
	var hub_at: int = -1
	if kind == "feature" or kind == "boss" or kind == "miniboss":
		count = maxi(count, 3)
		hub_at = _rng.randi_range(0, count - 2)
	elif starts.size() - 1 < remaining_after:
		count = maxi(count, 1)
		hub_at = _rng.randi_range(0, count - 1)
	var blocker_at: int = -1
	if spec["blocker"] and count > 0:
		blocker_at = _rng.randi_range(0, count - 1)
		if blocker_at == hub_at:
			blocker_at = (blocker_at + 1) % count
			if blocker_at == hub_at:
				blocker_at = -1
	for i: int in count:
		var roles: PackedStringArray = CONNECTORS
		if i == hub_at or (i != blocker_at and _rng.randf() < _stage.hub_chance):
			roles = HUBS
		var joined: Vector2i = _join(cur, roles, leg, i == blocker_at, "")
		if joined.x < 0 and roles == HUBS and i != hub_at:
			joined = _join(cur, CONNECTORS, leg, i == blocker_at, "")
		if joined.x < 0:
			return false
		cur = _exit_socket(joined)
		if cur.x < 0:
			return false
	return _join(cur, PackedStringArray([kind]), leg, false, kind).x >= 0


## Joins a section with one of [param roles] to the free socket [param from] (placed index, socket index). Returns the
## new section and the socket it joined by, or (-1, -1).
func _join(from: Vector2i, roles: PackedStringArray, leg: int, need_blocker: bool, terminal: String) -> Vector2i:
	var parent: RoomPlan.Placed = _plan.placed[from.x]
	var socket: SectionInfo.Socket = parent.info.sockets[from.y]
	var wanted: int = SectionInfo.opposite(socket.dir)
	var options: Array[int] = []
	var weights: Array[float] = []
	var info_of: Array[SectionInfo] = []
	for info: SectionInfo in _infos:
		if not _has_any_role(info, roles):
			continue
		if need_blocker and not _has_blocker(info):
			continue
		var uses: int = 0
		for p: RoomPlan.Placed in _plan.placed:
			if p.info == info:
				uses += 1
		for j: int in info.sockets.size():
			var s: SectionInfo.Socket = info.sockets[j]
			if s.dir == wanted and s.width == socket.width:
				options.append(j)
				info_of.append(info)
				weights.append(maxf(info.weight, 0.0) / float(1 + uses))
	var anchor: Vector2 = parent.world(socket.pos)
	while not options.is_empty():
		var at: int = _pick_index(weights)
		var info: SectionInfo = info_of[at]
		var own: int = options[at]
		var offset: Vector2 = anchor - info.sockets[own].pos
		options.remove_at(at)
		weights.remove_at(at)
		info_of.remove_at(at)
		if _overlaps(info, offset):
			continue
		var index: int = _add(info, offset, from.x, leg)
		if terminal != "" and not _terminal_fits(index, terminal):
			_plan.placed.pop_back()
			continue
		parent.used[from.y] = true
		_plan.placed[index].used[own] = true
		if terminal == "feature":
			_plan.feature_index = index
		elif terminal == "boss":
			_plan.boss_index = index
		elif terminal == "miniboss":
			_plan.miniboss_index = index
		return Vector2i(index, own)
	return Vector2i(-1, -1)


## Where a leg continues: a random free socket of the section just placed, other than the one it was joined by.
func _exit_socket(joined: Vector2i) -> Vector2i:
	var p: RoomPlan.Placed = _plan.placed[joined.x]
	var free: Array[int] = []
	for j: int in p.info.sockets.size():
		if not p.used[j]:
			free.append(j)
	if free.is_empty():
		return Vector2i(-1, -1)
	return Vector2i(joined.x, free[_rng.randi_range(0, free.size() - 1)])


## A terminal must be hidden from the spawn (doors, guards, the feature, the boss and the pentagram) and the feature and
## the boss hall must lie deep.
func _terminal_fits(index: int, kind: String) -> bool:
	var p: RoomPlan.Placed = _plan.placed[index]
	if kind == "door":
		for door: SectionInfo.Door in p.info.doors:
			if not _hidden(p.world(door.front)) or not _hidden(p.world(door.guard_pos)):
				return false
	elif kind == "feature":
		if p.depth < _settings.feature_min_depth or not _hidden(p.world(p.info.feature)):
			return false
	elif kind == "miniboss":
		if p.depth < _settings.miniboss_min_depth or not _hidden(p.world(p.info.miniboss)):
			return false
	elif kind == "boss":
		if p.depth < _settings.boss_min_depth or not _hidden(p.world(p.info.boss)) or not _hidden(p.world(p.info.pentagram)):
			return false
	return true


func _hidden(point: Vector2) -> bool:
	var half: Vector2 = _settings.spawn_view_half
	return not Rect2(_plan.spawn + _settings.spawn_view_offset - half, half * 2.0).has_point(point)
#endregion


#region Placement
func _add(info: SectionInfo, offset: Vector2, parent: int, leg: int) -> int:
	var p := RoomPlan.Placed.new()
	p.info = info
	p.offset = offset
	p.parent = parent
	p.leg = leg
	p.depth = _plan.placed[parent].depth + 1 if parent >= 0 else 0
	for j: int in info.sockets.size():
		p.used.append(false)
	_plan.placed.append(p)
	return _plan.placed.size() - 1


func _overlaps(info: SectionInfo, offset: Vector2) -> bool:
	for rect: Rect2 in info.floors:
		var moved := Rect2(rect.position + offset, rect.size)
		for p: RoomPlan.Placed in _plan.placed:
			for other: Rect2 in p.info.floors:
				if moved.intersects(Rect2(other.position + p.offset, other.size)):
					return true
	return false


func _open_starts() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i: int in _plan.placed.size():
		var p: RoomPlan.Placed = _plan.placed[i]
		if _is_terminal(p.info):
			continue
		for j: int in p.info.sockets.size():
			if not p.used[j]:
				out.append(Vector2i(i, j))
	return out


func _snapshot(count: int) -> Array:
	var saved: Array = []
	for i: int in count:
		saved.append(_plan.placed[i].used.duplicate())
	return saved


func _rollback(count: int, saved: Array) -> void:
	_plan.placed.resize(count)
	for i: int in count:
		var flags: Array = saved[i]
		for j: int in flags.size():
			_plan.placed[i].used[j] = flags[j]
	if _plan.feature_index >= count:
		_plan.feature_index = -1
	if _plan.boss_index >= count:
		_plan.boss_index = -1
	if _plan.miniboss_index >= count:
		_plan.miniboss_index = -1


func _optional_capacity() -> int:
	var total: int = 0
	for p: RoomPlan.Placed in _plan.placed:
		total += p.info.optionals.size()
	return total
#endregion


#region Decisions
## Which optional enemies stay, which door has which slot, the encounters, the gathering spots and the well.
func _decide(legs: Array[Dictionary], needed: int) -> void:
	var ramp: EncounterRamp = _recipe.ramp
	var used: Array[EncounterData] = []
	if _plan.boss_index >= 0:
		_plan.boss_encounter = _plan.placed[_plan.boss_index].info.boss_encounter
		if _plan.boss_encounter != null:
			used.append(_plan.boss_encounter)
	if _plan.miniboss_index >= 0 and ramp != null:
		_plan.miniboss_encounter = ramp.pick_miniboss(_plan.level, _rng)
	# Doors: slots in a random order.
	var doors: Array[Vector2i] = []
	for i: int in _plan.placed.size():
		for k: int in _plan.placed[i].info.doors.size():
			doors.append(Vector2i(i, k))
	_shuffle(doors)
	for slot: int in doors.size():
		_plan.door_slots[doors[slot]] = slot
	for door: Vector2i in doors:
		var encounter: EncounterData = ramp.pick(_plan.level, true, _rng, used) if ramp != null else null
		if encounter != null:
			used.append(encounter)
		_plan.guard_encounters[door] = encounter
	# Optional enemies: the blockers of the planned legs first, then at random.
	var slots: Array[Vector2i] = []
	for i: int in _plan.placed.size():
		for k: int in _plan.placed[i].info.optionals.size():
			slots.append(Vector2i(i, k))
	var picks: Array[Vector2i] = []
	for leg: int in legs.size():
		if not legs[leg]["blocker"] or picks.size() >= needed:
			continue
		var gates: Array[Vector2i] = []
		for slot: Vector2i in slots:
			if _plan.placed[slot.x].leg == leg and _plan.placed[slot.x].info.optionals[slot.y].flag:
				gates.append(slot)
		if not gates.is_empty():
			picks.append(gates[_rng.randi_range(0, gates.size() - 1)])
	var rest: Array[Vector2i] = []
	for slot: Vector2i in slots:
		if not picks.has(slot):
			rest.append(slot)
	_shuffle(rest)
	while picks.size() < needed and not rest.is_empty():
		picks.append(rest.pop_back())
	for slot: Vector2i in picks:
		var encounter: EncounterData = ramp.pick(_plan.level, false, _rng, used) if ramp != null else null
		if encounter != null:
			used.append(encounter)
		_plan.optional_picks[slot] = encounter
	# Gathering spots: the entry and feature ones stay, others up to the cap.
	var always: Array[Vector2i] = []
	var others: Array[Vector2i] = []
	for i: int in _plan.placed.size():
		for k: int in _plan.placed[i].info.spots.size():
			if _plan.placed[i].info.spots[k].always:
				always.append(Vector2i(i, k))
			else:
				others.append(Vector2i(i, k))
	for spot: Vector2i in always:
		_plan.kept_spots[spot] = true
	_shuffle(others)
	var keep: int = mini(others.size(), maxi(RoomStage.roll(_stage.gather_spots, _rng), 0))
	for n: int in keep:
		_plan.kept_spots[others[n]] = true
	if _rng.randf() < _stage.well_chance:
		var candidates: Array[Vector2i] = []
		for i: int in _plan.placed.size():
			for k: int in _plan.placed[i].info.spots.size():
				var spot: SectionInfo.Slot = _plan.placed[i].info.spots[k]
				if spot.flag and not spot.always:
					candidates.append(Vector2i(i, k))
		if not candidates.is_empty():
			_plan.well = candidates[_rng.randi_range(0, candidates.size() - 1)]
			_plan.kept_spots[_plan.well] = true
#endregion


#region Random helpers
func _range(bounds: Vector2i) -> int:
	return _rng.randi_range(mini(bounds.x, bounds.y), maxi(bounds.x, bounds.y))


func _pick_weighted(infos: Array[SectionInfo]) -> SectionInfo:
	var weights: Array[float] = []
	for info: SectionInfo in infos:
		weights.append(maxf(info.weight, 0.0))
	return infos[_pick_index(weights)]


func _pick_index(weights: Array[float]) -> int:
	var total: float = 0.0
	for w: float in weights:
		total += w
	if total <= 0.0:
		return _rng.randi_range(0, weights.size() - 1)
	var roll: float = _rng.randf() * total
	for i: int in weights.size():
		roll -= weights[i]
		if roll <= 0.0:
			return i
	return weights.size() - 1


func _shuffle(items: Array[Vector2i]) -> void:
	for i: int in range(items.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp: Vector2i = items[i]
		items[i] = items[j]
		items[j] = tmp


static func _has_any_role(info: SectionInfo, roles: PackedStringArray) -> bool:
	for role: String in roles:
		if info.has_role(role):
			return true
	return false


static func _has_blocker(info: SectionInfo) -> bool:
	for slot: SectionInfo.Slot in info.optionals:
		if slot.flag:
			return true
	return false


static func _is_terminal(info: SectionInfo) -> bool:
	return info.has_role("door") or info.has_role("feature") or info.has_role("chamber") or info.has_role("boss") \
			or info.has_role("miniboss")
#endregion
