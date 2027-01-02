class_name SectionLint
extends RefCounted
## Checks a section against the authoring rules of [RoomSection] (the editor shows the result as configuration
## warnings; a test runs it over the whole library). Node-free: it reads a [SectionInfo].

const TERMINAL_ROLES: PackedStringArray = ["door", "feature", "chamber", "boss", "miniboss"]
const BOUNDARY_STEP := 0.5


## The problems of [param info]; empty when it is fine.
static func check(info: SectionInfo) -> PackedStringArray:
	var problems := PackedStringArray()
	for text: String in info.read_problems:
		problems.append(text)
	if info.floors.is_empty():
		problems.append("no GroundPatch: a section needs ground")
		return problems
	if info.roles.is_empty():
		problems.append("no role in the SectionData")
	_check_grid(info, problems)
	_check_sockets(info, problems)
	_check_walls_inside(info, problems)
	_check_roles(info, problems)
	_check_cosmetics(info, problems)
	if problems.is_empty():
		_check_leaks(info, problems)
		_check_connected(info, problems)
	if problems.is_empty():
		_check_solids(info, problems)
	return problems


static func _check_grid(info: SectionInfo, problems: PackedStringArray) -> void:
	for rect: Rect2 in info.floors:
		for corner: Vector2 in [rect.position, rect.end]:
			if not _on_grid(corner):
				problems.append("ground corner %s is off the 1 m grid (use even sizes and whole-metre positions)" % corner)
				return


static func _check_sockets(info: SectionInfo, problems: PackedStringArray) -> void:
	for socket: SectionInfo.Socket in info.sockets:
		if not SectionSocket.WIDTHS.has(socket.width):
			problems.append("socket at %s has width %d (use 4, 6 or 8)" % [socket.pos, socket.width])
		if not _on_grid(socket.pos):
			problems.append("socket at %s is off the 1 m grid" % socket.pos)
			continue
		var inside: Vector2 = socket.pos - SectionInfo.step(socket.dir) * 0.25
		var outside: Vector2 = socket.pos + SectionInfo.step(socket.dir) * 0.25
		if not _in_floor(info, inside) or _in_floor(info, outside):
			problems.append("socket at %s is not on the boundary of the ground, facing out" % socket.pos)
			continue
		var along: Vector2 = SectionInfo.step((socket.dir + 1) % 4)
		for side_sign: float in [-1.0, 1.0]:
			var edge: Vector2 = socket.pos + along * side_sign * (socket.width * 0.5 - 0.25) - SectionInfo.step(socket.dir) * 0.25
			if not _in_floor(info, edge):
				problems.append("socket at %s is wider than the ground behind it" % socket.pos)
				break


static func _check_walls_inside(info: SectionInfo, problems: PackedStringArray) -> void:
	for wall: Rect2 in info.walls:
		var inside: bool = false
		for rect: Rect2 in info.floors:
			if rect.grow(0.01).encloses(wall):
				inside = true
				break
		if not inside:
			problems.append("a wall at %s sticks out of the ground (walls stand inside the footprint)" % wall.get_center())
			return


static func _check_roles(info: SectionInfo, problems: PackedStringArray) -> void:
	var sockets: int = info.sockets.size()
	if info.has_role("entry"):
		if not info.has_spawn:
			problems.append("an entry section needs a Spawn marker")
		if sockets < 1:
			problems.append("an entry section needs a socket")
		var near: bool = false
		for spot: SectionInfo.Slot in info.spots:
			if info.has_spawn and spot.pos.distance_to(info.spawn) <= 5.5:
				near = true
		if not near:
			problems.append("an entry section needs a gathering spot within 5.5 m of the Spawn")
		if info.has_spawn:
			# The small pentagram that takes her home lies there.
			var things: Array[Vector2] = []
			for spot: SectionInfo.Slot in info.spots:
				things.append(spot.pos)
			var covers: Array[Rect2] = []
			for solid: SectionInfo.Solid in info.solids:
				covers.append(solid.box)
			problems.append_array(PackedStringArray(WayHome.problems(info.spawn, info.floors, info.walls, things, covers)))
			for slot: SectionInfo.CosmeticSlotInfo in info.cosmetics:
				if slot.pos.distance_to(info.spawn) < WayHome.SLOT_CLEAR:
					problems.append("cosmetic slot at %s is too close to the way home at the spawn" % slot.pos)
		if not info.optionals.is_empty() or not info.doors.is_empty():
			problems.append("an entry section is peaceful: no enemies or doors")
	elif info.has_spawn:
		problems.append("only an entry section has a Spawn")
	if info.has_role("corridor") or info.has_role("corner"):
		if sockets != 2:
			problems.append("a corridor or corner has exactly two sockets (has %d)" % sockets)
	if info.has_role("hub") and sockets < 3:
		problems.append("a hub has three or more sockets (has %d)" % sockets)
	for role: String in TERMINAL_ROLES:
		if info.has_role(role) and sockets != 1:
			problems.append("a %s section has exactly one socket (has %d)" % [role, sockets])
	if info.has_role("door"):
		if info.doors.size() != 1:
			problems.append("a door section has exactly one ExitDoor (has %d)" % info.doors.size())
		for door: SectionInfo.Door in info.doors:
			if not door.has_guard:
				problems.append("the door of slot %d has no guard (a WorldEnemy GUARD with the same door_slot)" % door.local_slot)
			if not door.faces_camera():
				problems.append("the door of slot %d does not face the camera (it stands on the far, north wall, not rotated)" % door.local_slot)
			elif _in_floor(info, door.pos + SectionInfo.step(SectionInfo.Dir.NORTH)):
				problems.append("the door of slot %d is not on the far (north) wall: there is floor behind it" % door.local_slot)
	elif not info.doors.is_empty():
		problems.append("only a door section has an ExitDoor")
	if info.has_role("feature") != info.has_feature:
		problems.append("a feature section (and only it) has the FeatureSpot")
	_check_boss(info, problems)
	_check_den(info, problems)
	_check_shop(info, problems)


## The least side of a giant column's block ([member InnerWallSet.pillar_min_side]), and the side from which it takes the
## wide drawings: the shopkeeper's are normal ones.
const COLUMN_SIDE := 1.5
const WIDE_COLUMN_SIDE := 2.0


## A shopkeeper's chamber (tag `shop`) is a feature section whose FeatureSpot is the middle of a square of four normal
## giant columns, and it has no other column.
static func _check_shop(info: SectionInfo, problems: PackedStringArray) -> void:
	if not info.is_shop():
		return
	if info.roles.size() != 1 or not info.has_role("feature"):
		problems.append("a shop chamber has the role feature and no other")
	var corners: Dictionary[Vector2i, bool] = {}
	var reach: float = -1.0
	var square: bool = true
	var columns: int = 0
	for wall: Rect2 in info.walls:
		var side: float = minf(wall.size.x, wall.size.y)
		if side < COLUMN_SIDE - 0.001:
			continue
		columns += 1
		var off: Vector2 = wall.get_center() - info.feature
		if reach < 0.0:
			reach = absf(off.x)
		square = square and side < WIDE_COLUMN_SIDE and reach > 0.0 and is_equal_approx(absf(off.x), reach) \
				and is_equal_approx(absf(off.y), reach)
		corners[Vector2i(off.sign())] = true
	if columns != 4 or corners.size() != 4 or not square:
		problems.append("a shop chamber has four giant columns (1.5 m blocks) in a square round its FeatureSpot, and no others")


## The den is a miniboss room's destination: it holds the one miniboss (its fight comes from the encounter ramp), it has
## no other role (so no other room gets it), and nothing else holds a miniboss.
static func _check_den(info: SectionInfo, problems: PackedStringArray) -> void:
	if info.has_role("miniboss"):
		if info.roles.size() != 1:
			problems.append("a den section has no other role (any other role would put the miniboss in other rooms)")
		if info.minibosses != 1:
			problems.append("a den section has exactly one miniboss (has %d)" % info.minibosses)
	elif info.minibosses > 0:
		problems.append("only a den section holds a miniboss")


## The boss section is the final room's destination (ADR the-final-room-is-stitched-around-one-boss-section): it holds the
## one boss with its own encounter and the pentagram, it has no other role (the generator then places it nowhere but in
## the final room), and nothing else holds a boss or a pentagram.
static func _check_boss(info: SectionInfo, problems: PackedStringArray) -> void:
	if info.has_role("boss"):
		if info.roles.size() != 1:
			problems.append("a boss section has no other role (any other role would put the boss in other rooms)")
		if info.bosses != 1:
			problems.append("a boss section has exactly one boss (has %d)" % info.bosses)
		elif info.boss_encounter == null or info.boss_encounter.enemies.is_empty():
			problems.append("the boss has no encounter (set the boss fight on the WorldEnemy itself)")
		if info.pentagrams != 1:
			problems.append("a boss section has exactly one Pentagram (has %d)" % info.pentagrams)
	else:
		if info.bosses > 0:
			problems.append("only a boss section holds a boss")
		if info.pentagrams > 0:
			problems.append("only a boss section holds the pentagram")


## Cosmetic slots stay clear of everything that matters and of the lanes between sockets: a prop
## must never hide or block a gathering spot, a door, an enemy or the way in ([SolidPropCheck] looks at the built plan).
const COSMETIC_MAX := 8
const COSMETIC_FROM_SOCKET := 2.5
const COSMETIC_FROM_THINGS := 1.6
const COSMETIC_FROM_WALL := 0.3
const COSMETIC_WALL_REACH := 1.3


static func _check_cosmetics(info: SectionInfo, problems: PackedStringArray) -> void:
	if info.cosmetics.size() > COSMETIC_MAX:
		problems.append("%d cosmetic slots (at most %d)" % [info.cosmetics.size(), COSMETIC_MAX])
	var things: Array[Vector2] = []
	for slot: SectionInfo.Slot in info.optionals:
		things.append(slot.pos)
	for slot: SectionInfo.Slot in info.spots:
		things.append(slot.pos)
	for door: SectionInfo.Door in info.doors:
		things.append(door.pos)
		things.append(door.front)
		if door.has_guard:
			things.append(door.guard_pos)
	if info.has_spawn:
		things.append(info.spawn)
	if info.has_feature:
		things.append(info.feature)
	if info.bosses > 0:
		things.append(info.boss)
	if info.minibosses > 0:
		things.append(info.miniboss)
	if info.pentagrams > 0:
		things.append(info.pentagram)
	for slot: SectionInfo.CosmeticSlotInfo in info.cosmetics:
		if not _in_floor(info, slot.pos):
			problems.append("cosmetic slot at %s is not on the ground" % slot.pos)
			continue
		var blocked: bool = false
		for wall: Rect2 in info.walls:
			if wall.grow(COSMETIC_FROM_WALL).has_point(slot.pos):
				problems.append("cosmetic slot at %s is inside a wall" % slot.pos)
				blocked = true
				break
		if blocked:
			continue
		for socket: SectionInfo.Socket in info.sockets:
			if socket.pos.distance_to(slot.pos) < COSMETIC_FROM_SOCKET:
				problems.append("cosmetic slot at %s is in the way of the socket at %s" % [slot.pos, socket.pos])
				break
		for thing: Vector2 in things:
			if thing.distance_to(slot.pos) < COSMETIC_FROM_THINGS:
				problems.append("cosmetic slot at %s is too close to something at %s" % [slot.pos, thing])
				break
		if slot.placement == CosmeticProp.Placement.WALL and _distance_to_walls(info, slot.pos) > COSMETIC_WALL_REACH:
			problems.append("wall cosmetic slot at %s is not near a wall" % slot.pos)


static func _distance_to_walls(info: SectionInfo, at: Vector2) -> float:
	var best: float = INF
	for wall: Rect2 in info.walls:
		var nearest := Vector2(clampf(at.x, wall.position.x, wall.end.x), clampf(at.y, wall.position.y, wall.end.y))
		best = minf(best, nearest.distance_to(at))
	return best


## The section's boundary must be walled except at its sockets.
static func _check_leaks(info: SectionInfo, problems: PackedStringArray) -> void:
	var grid := WalkGrid.new(info.floors, info.walls)
	for rect: Rect2 in info.floors:
		for side: int in 4:
			var along: Vector2 = SectionInfo.step((side + 1) % 4)
			var out: Vector2 = SectionInfo.step(side)
			var middle: Vector2 = rect.get_center() + out * (rect.size * 0.5 * out.abs()).length()
			var half: float = (rect.size * along.abs()).length() * 0.5
			var t: float = -half + BOUNDARY_STEP * 0.5
			while t < half:
				var edge: Vector2 = middle + along * t
				var inside: Vector2 = edge - out * 0.25
				var beyond: Vector2 = edge + out * 0.25
				t += BOUNDARY_STEP
				if _in_floor(info, beyond):
					continue
				if grid.is_open_ground(inside) and not _in_socket(info, edge):
					problems.append("the boundary is open at %s (a wall is missing)" % edge)
					return


## Every socket, door, spot, enemy, the spawn and the feature must be joined to every other inside the section.
static func _check_connected(info: SectionInfo, problems: PackedStringArray) -> void:
	var closed: Vector2 = _first_unreached(info, info.walls)
	if closed != Vector2.INF:
		problems.append("%s cannot be reached from the first socket or spot (a wall closes the way)" % closed)


## Metres a solid decoration placed by hand keeps from the pentagram's drawing and from a boss's body.
const SOLID_CLEAR := 1.0
## Extra metres beside each solid decoration: with [constant WalkGrid.AGENT_RADIUS] a way past one is 2 m wide.
const SOLID_WAY := 0.5


## Solid decorations placed by hand leave the ways open, 2 m wide, and the boss and the pentagram free.
static func _check_solids(info: SectionInfo, problems: PackedStringArray) -> void:
	if info.solids.is_empty():
		return
	var closed: Array[Rect2] = info.walls.duplicate()
	for solid: SectionInfo.Solid in info.solids:
		closed.append(solid.box.grow(SOLID_WAY))
		var nearest: Vector2 = info.pentagram.clamp(solid.box.position, solid.box.end)
		if info.pentagrams > 0 and nearest.distance_to(info.pentagram) < BossGloom.PENTAGRAM_REACH + SOLID_CLEAR:
			problems.append("%s stands on or beside the pentagram" % solid.path)
		if info.bosses > 0 and Rect2(info.boss - info.boss_body * 0.5, info.boss_body).grow(SOLID_CLEAR).intersects(solid.box):
			problems.append("%s stands in or beside the boss" % solid.path)
	var cut_off: Vector2 = _first_unreached(info, closed)
	if cut_off != Vector2.INF:
		problems.append("the solid decorations leave no way of 2 m to %s" % cut_off)


## The first thing of the section that cannot be reached from its first one with [param walls] standing; INF: all can.
static func _first_unreached(info: SectionInfo, walls: Array[Rect2]) -> Vector2:
	var grid := WalkGrid.new(info.floors, walls)
	var points: Array[Vector2] = []
	for socket: SectionInfo.Socket in info.sockets:
		points.append(socket.pos - SectionInfo.step(socket.dir) * 1.0)
	for door: SectionInfo.Door in info.doors:
		points.append(door.front)
	for spot: SectionInfo.Slot in info.spots:
		points.append(spot.pos)
	if info.has_spawn:
		points.append(info.spawn)
	if info.has_feature:
		points.append(info.feature)
	if info.bosses > 0:
		points.append(info.boss)
	if info.minibosses > 0:
		points.append(info.miniboss)
	if info.pentagrams > 0:
		points.append(info.pentagram)
	if points.size() < 2:
		return Vector2.INF
	if not grid.flood(points[0]):
		return points[0]
	for point: Vector2 in points:
		if not grid.reached(point, 1.6):
			return point
	return Vector2.INF


static func _in_floor(info: SectionInfo, point: Vector2) -> bool:
	for rect: Rect2 in info.floors:
		if rect.has_point(point):
			return true
	return false


static func _in_socket(info: SectionInfo, point: Vector2) -> bool:
	for socket: SectionInfo.Socket in info.sockets:
		var along: Vector2 = SectionInfo.step((socket.dir + 1) % 4)
		var delta: Vector2 = point - socket.pos
		if absf(delta.dot(SectionInfo.step(socket.dir))) <= 0.3 and absf(delta.dot(along)) <= socket.width * 0.5:
			return true
	return false


static func _on_grid(point: Vector2) -> bool:
	return is_equal_approx(point.x, roundf(point.x)) and is_equal_approx(point.y, roundf(point.y))
