class_name SectionKit
extends RefCounted
## Room sections built by hand as plain [SectionInfo] data (no scenes), for tests of the generator, the plan check and
## the walk grid: a small library with an entry, corridors, a hub, chambers, door bays and feature chambers in every
## direction, and a recipe over it.


## The kind of room the kit's one generic scenario rules: any room that is neither the miniboss nor the final one.
const KIND: MapNodeData.Kind = MapNodeData.Kind.ALTAR


## A section of [param size] centred on its origin. [param sockets]: [direction, offset along the edge] pairs.
static func make(id: String, roles: Array[String], size: Vector2, sockets: Array = []) -> SectionInfo:
	var info := SectionInfo.new()
	info.id = StringName(id)
	info.roles = PackedStringArray(roles)
	info.floors.append(Rect2(-size * 0.5, size))
	for entry: Array in sockets:
		var socket := SectionInfo.Socket.new()
		socket.dir = entry[0]
		var offset: float = entry[1]
		match socket.dir:
			SectionInfo.Dir.NORTH:
				socket.pos = Vector2(offset, -size.y * 0.5)
			SectionInfo.Dir.SOUTH:
				socket.pos = Vector2(offset, size.y * 0.5)
			SectionInfo.Dir.EAST:
				socket.pos = Vector2(size.x * 0.5, offset)
			_:
				socket.pos = Vector2(-size.x * 0.5, offset)
		info.sockets.append(socket)
	return info


static func slot(x: float, z: float, flag: bool = false, always: bool = false) -> SectionInfo.Slot:
	var s := SectionInfo.Slot.new()
	s.pos = Vector2(x, z)
	s.flag = flag
	s.always = always
	return s


## A door bay whose socket faces [param socket_dir], its door in the wall on the [param door_dir] side (the far wall,
## the only one the checks accept).
static func door_bay(id: String, socket_dir: int, door_dir: int = SectionInfo.Dir.NORTH) -> SectionInfo:
	var info: SectionInfo = make(id, ["door"] as Array[String], Vector2(10, 10), [[socket_dir, 0]])
	var outward: Vector2 = SectionInfo.step(door_dir)
	var door := SectionInfo.Door.new()
	door.pos = outward * 4.75
	door.front = outward * 2.95
	door.guard_pos = outward * 3.15
	door.has_guard = true
	info.doors.append(door)
	return info


static func feature_chamber(id: String, socket_dir: int) -> SectionInfo:
	var info: SectionInfo = make(id, ["feature"] as Array[String], Vector2(10, 10), [[socket_dir, 0]])
	info.has_feature = true
	info.feature = -SectionInfo.step(socket_dir) * 3.0
	return info


## A boss hall whose socket faces [param socket_dir]: the boss stands in the middle, the pentagram behind it.
static func boss_hall(id: String, socket_dir: int) -> SectionInfo:
	var info: SectionInfo = make(id, ["boss"] as Array[String], Vector2(10, 10), [[socket_dir, 0]])
	var inward: Vector2 = -SectionInfo.step(socket_dir)
	info.bosses = 1
	info.boss = inward * 1.0
	info.boss_encounter = EncounterData.new()
	info.boss_encounter.resource_name = "boss"
	info.pentagrams = 1
	info.pentagram = inward * 3.5
	return info


## A den whose socket faces [param socket_dir]: the miniboss stands in the middle (its fight comes from the ramp).
static func den(id: String, socket_dir: int) -> SectionInfo:
	var info: SectionInfo = make(id, ["miniboss"] as Array[String], Vector2(10, 10), [[socket_dir, 0]])
	info.minibosses = 1
	info.miniboss = -SectionInfo.step(socket_dir) * 1.0
	return info


static func chamber(id: String, socket_dir: int, optionals: int = 2) -> SectionInfo:
	var info: SectionInfo = make(id, ["chamber"] as Array[String], Vector2(10, 10), [[socket_dir, 0]])
	for i: int in optionals:
		info.optionals.append(slot(-2.0 + 4.0 * i, 0.0, false))
	info.spots.append(slot(0, 3, true))
	return info


## A library with every role in every direction, but no door bay entered from the north (all sockets 6 wide).
static func infos() -> Array[SectionInfo]:
	var out: Array[SectionInfo] = []
	var entry: SectionInfo = make("entry", ["entry"] as Array[String], Vector2(10, 10),
			[[SectionInfo.Dir.EAST, 0], [SectionInfo.Dir.SOUTH, 0], [SectionInfo.Dir.NORTH, 0], [SectionInfo.Dir.WEST, 0]])
	entry.has_spawn = true
	entry.spawn = Vector2(-1, 0)
	entry.spots.append(slot(-2, 2))
	entry.spots.append(slot(-2, -2))
	out.append(entry)
	var ew: SectionInfo = make("corridor_ew", ["corridor"] as Array[String], Vector2(14, 6),
			[[SectionInfo.Dir.WEST, 0], [SectionInfo.Dir.EAST, 0]])
	ew.optionals.append(slot(0, 0, true))
	out.append(ew)
	out.append(make("corridor_ns", ["corridor"] as Array[String], Vector2(6, 14),
			[[SectionInfo.Dir.NORTH, 0], [SectionInfo.Dir.SOUTH, 0]]))
	for pair: Array in [[SectionInfo.Dir.NORTH, SectionInfo.Dir.EAST], [SectionInfo.Dir.NORTH, SectionInfo.Dir.WEST],
			[SectionInfo.Dir.SOUTH, SectionInfo.Dir.EAST], [SectionInfo.Dir.SOUTH, SectionInfo.Dir.WEST]]:
		out.append(make("corner_%d%d" % [pair[0], pair[1]], ["corner"] as Array[String], Vector2(6, 6),
				[[pair[0], 0], [pair[1], 0]]))
	var hub: SectionInfo = make("hub", ["hub"] as Array[String], Vector2(12, 12),
			[[SectionInfo.Dir.NORTH, 0], [SectionInfo.Dir.EAST, 0], [SectionInfo.Dir.SOUTH, 0], [SectionInfo.Dir.WEST, 0]])
	hub.optionals.append(slot(0, 0))
	out.append(hub)
	for d: int in 4:
		out.append(chamber("chamber_%d" % d, d))
		if d != SectionInfo.Dir.NORTH:
			out.append(door_bay("door_%d" % d, d))
		out.append(feature_chamber("feature_%d" % d, d))
		out.append(boss_hall("boss_%d" % d, d))
		out.append(den("den_%d" % d, d))
	return out


static func recipe() -> RoomRecipe:
	var recipe := RoomRecipe.new()
	recipe.library = SectionLibrary.from_infos(infos())
	recipe.ramp = ramp()
	recipe.settings = settings()
	return recipe


## Generation settings in memory: one combat scenario with rows at levels 1, 2 and 4 (3, 4 and 6 fights), no wells.
static func settings() -> GenerationSettings:
	var settings := GenerationSettings.new()
	settings.spawn_view_half = Vector2(6, 6)
	var scenario := RoomScenario.new()
	for row: Vector2i in [Vector2i(1, 3), Vector2i(2, 4), Vector2i(4, 6)]:
		var stage := RoomStage.new()
		stage.from_level = row.x
		stage.fights = Vector2i(row.y, row.y)
		stage.well_chance = 0.0
		stage.door_connectors = Vector2i(1, 3)
		stage.extra_legs = Vector2i(0, 2)
		scenario.stages.append(stage)
	scenario.kind = KIND
	settings.scenarios = [scenario] as Array[RoomScenario]
	# The miniboss room follows the same rows (its own scenario: a kind without one has no table).
	var miniboss := RoomScenario.new()
	miniboss.kind = MapNodeData.Kind.MINIBOSS
	miniboss.stages = scenario.stages
	settings.scenarios.append(miniboss)
	# The final room: three fights (the boss and two optional enemies), a way of three to four connectors to the hall.
	var final := RoomScenario.new()
	var row := RoomStage.new()
	row.fights = Vector2i(3, 3)
	row.well_chance = 0.0
	row.feature_connectors = Vector2i(3, 4)
	row.extra_legs = Vector2i(0, 2)
	final.stages.append(row)
	settings.final_scenario = final
	return settings


## A ramp of [param count] distinct one-enemy encounters that fit every level.
static func ramp(count: int = 12) -> EncounterRamp:
	var ramp := EncounterRamp.new()
	for i: int in count:
		var entry := EncounterRampEntry.new()
		entry.encounter = EncounterData.new()
		entry.encounter.resource_name = "enc%d" % i
		entry.min_level = 1
		entry.max_level = 99
		ramp.entries.append(entry)
	var hard := EncounterRampEntry.new()
	hard.encounter = EncounterData.new()
	hard.encounter.resource_name = "hard"
	hard.as_guard = false
	hard.as_optional = false
	hard.as_miniboss = true
	ramp.entries.append(hard)
	return ramp
