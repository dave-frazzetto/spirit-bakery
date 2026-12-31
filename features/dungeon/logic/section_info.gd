class_name SectionInfo
extends RefCounted
## What the generator knows about one room section, read once from its scene (node-free from then on, so the generator
## and its checks run on plain data and tests can build sections by hand). Coordinates are metres on the ground plane
## (x, z) in the section's own frame; a placed section is shifted by an integer offset.

enum Dir { NORTH, EAST, SOUTH, WEST }

## A socket: where another section joins.
class Socket:
	extends RefCounted
	var pos: Vector2 = Vector2.ZERO
	var dir: int = Dir.EAST
	var width: int = 6

## A place in the section that holds something (an optional enemy, a gathering spot).
class Slot:
	extends RefCounted
	var path: NodePath = NodePath()
	var pos: Vector2 = Vector2.ZERO
	## Optional enemy: the ground its body takes (width, depth).
	var body: Vector2 = Vector2.ZERO
	## Optional enemy: stands in a gate that closes the way. Gathering spot: a well may replace it.
	var flag: bool = false
	## Gathering spot: always kept (it belongs to the feature). Of an entry section's spots one is kept.
	var always: bool = false

## A cosmetic prop slot ([CosmeticSlot]).
class CosmeticSlotInfo:
	extends RefCounted
	var path: NodePath = NodePath()
	var pos: Vector2 = Vector2.ZERO
	var placement: int = CosmeticProp.Placement.FLOOR
	var max_size: int = CosmeticProp.Size.SMALL
	var fill_chance: float = 0.8

## A decoration placed by hand that stops the witch: the box at its foot.
class Solid:
	extends RefCounted
	var path: NodePath = NodePath()
	var box: Rect2 = Rect2()

## An exit door: [member front] is where the witch stands to use it.
class Door:
	extends RefCounted
	var path: NodePath = NodePath()
	var local_slot: int = 0
	var pos: Vector2 = Vector2.ZERO
	var front: Vector2 = Vector2.ZERO
	var guard_pos: Vector2 = Vector2.ZERO
	var guard_body: Vector2 = Vector2.ZERO
	var has_guard: bool = false

	## True when it faces south, toward the camera (ADR dungeon-doors-stand-on-the-far-wall-and-face-the-camera).
	func faces_camera() -> bool:
		return pos.direction_to(front).dot(SectionInfo.step(Dir.SOUTH)) > 0.99

const HALF_WALL := 0.25
## The tag of the shopkeeper's chambers: feature sections for SHOP rooms and for nothing else.
const SHOP_TAG := "shop"

var id: StringName = &""
var scene: PackedScene
var roles: PackedStringArray = []
var tags: PackedStringArray = []
var weight: float = 1.0
var min_level: int = 1
var max_level: int = 99
var floors: Array[Rect2] = []
var walls: Array[Rect2] = []
## The ground no other section may take ([member SectionData.margin]); empty = its own floors.
var claims: Array[Rect2] = []
var sockets: Array[Socket] = []
var doors: Array[Door] = []
var optionals: Array[Slot] = []
var spots: Array[Slot] = []
var cosmetics: Array[CosmeticSlotInfo] = []
var solids: Array[Solid] = []
var has_spawn: bool = false
var spawn: Vector2 = Vector2.ZERO
var has_feature: bool = false
var feature: Vector2 = Vector2.ZERO
## The boss of a boss section: where it stands, and the fight it holds (the section names its own encounter).
var bosses: int = 0
var boss: Vector2 = Vector2.ZERO
var boss_body: Vector2 = Vector2.ZERO
var boss_encounter: EncounterData
## The miniboss of a den section: where it stands (the generator gives it a fight from the ramp).
var minibosses: int = 0
var miniboss: Vector2 = Vector2.ZERO
var miniboss_body: Vector2 = Vector2.ZERO
## The pentagram of a boss section.
var pentagrams: int = 0
var pentagram: Vector2 = Vector2.ZERO
## Problems found while reading (a missing data resource, a duplicate enemy name): [SectionLint] reports them.
var read_problems: PackedStringArray = []


static func opposite(dir: int) -> int:
	return (dir + 2) % 4


## The unit step of [param dir] on the ground plane (north is -z).
static func step(dir: int) -> Vector2:
	match dir:
		Dir.NORTH:
			return Vector2(0, -1)
		Dir.EAST:
			return Vector2(1, 0)
		Dir.SOUTH:
			return Vector2(0, 1)
		_:
			return Vector2(-1, 0)


func has_role(role: String) -> bool:
	return roles.has(role)


## True for one of the shopkeeper's chambers.
func is_shop() -> bool:
	return tags.has(SHOP_TAG)


## Instantiates [param scene], reads it and frees it. Null when the root is not a [RoomSection].
static func from_scene(scene: PackedScene) -> SectionInfo:
	if scene == null:
		return null
	var instance: Node = scene.instantiate()
	var section := instance as RoomSection
	if section == null:
		push_error("SectionInfo: %s does not have a RoomSection root" % scene.resource_path)
		instance.free()
		return null
	var info: SectionInfo = from_instance(section, scene)
	section.free()
	return info


## Reads an instantiated section (not necessarily in the tree).
static func from_instance(section: RoomSection, scene: PackedScene) -> SectionInfo:
	var info := SectionInfo.new()
	info.scene = scene
	var margin: float = 0.0
	info.id = StringName(scene.resource_path.get_file().get_basename()) if scene != null else StringName(section.name)
	if section.data == null:
		info.read_problems.append("no SectionData on the root")
	else:
		info.roles = PackedStringArray(section.data.roles)
		info.tags = PackedStringArray(section.data.tags)
		info.weight = section.data.weight
		info.min_level = section.data.min_level
		info.max_level = section.data.max_level
		margin = section.data.margin
	for node: Node in section.find_all(GroundPatch):
		var patch := node as GroundPatch
		var xf: Transform3D = _local(patch, section)
		info.floors.append(Rect2(Vector2(xf.origin.x, xf.origin.z) - patch.size * 0.5, patch.size))
	var wall_names: Dictionary[StringName, bool] = {}
	for node: Node in section.find_all(WallBlock):
		var wall := node as WallBlock
		info.walls.append(_box_rect(_local(wall, section), wall.size))
	for node: Node in section.find_all(SectionSocket):
		var marker := node as SectionSocket
		var socket := Socket.new()
		var origin: Vector3 = _local(marker, section).origin
		socket.pos = Vector2(origin.x, origin.z)
		socket.dir = int(marker.facing)
		socket.width = marker.width
		info.sockets.append(socket)
	if margin > 0.0:
		info.claims = _claims(info, margin)
	var guards: Dictionary[int, Vector2] = {}
	var guard_bodies: Dictionary[int, Vector2] = {}
	for node: Node in section.find_all(WorldEnemy):
		var enemy := node as WorldEnemy
		var origin: Vector3 = _local(enemy, section).origin
		var body: Vector2 = _box_rect(_local(enemy, section), enemy.body_size).size
		if wall_names.has(enemy.name):
			info.read_problems.append("two enemies are named '%s'" % enemy.name)
		wall_names[enemy.name] = true
		if enemy.role == RoomRules.Role.GUARD:
			guards[enemy.door_slot] = Vector2(origin.x, origin.z)
			guard_bodies[enemy.door_slot] = body
		elif enemy.role == RoomRules.Role.OPTIONAL:
			var slot := Slot.new()
			slot.path = section.get_path_to(enemy)
			slot.pos = Vector2(origin.x, origin.z)
			slot.body = body
			slot.flag = enemy.is_in_group(&"blocker")
			info.optionals.append(slot)
		elif enemy.role == RoomRules.Role.BOSS and info.has_role("boss"):
			info.bosses += 1
			info.boss = Vector2(origin.x, origin.z)
			info.boss_body = body
			info.boss_encounter = enemy.encounter
		elif enemy.role == RoomRules.Role.MINIBOSS and info.has_role("miniboss"):
			info.minibosses += 1
			info.miniboss = Vector2(origin.x, origin.z)
			info.miniboss_body = body
		else:
			info.read_problems.append("'%s' is a boss: only a boss section holds one, only a miniboss den a miniboss" % enemy.name)
	for node: Node in section.find_all(ExitDoor):
		var door_node := node as ExitDoor
		var xf: Transform3D = _local(door_node, section)
		var door := Door.new()
		door.path = section.get_path_to(door_node)
		door.local_slot = door_node.slot
		door.pos = Vector2(xf.origin.x, xf.origin.z)
		# A closed door is a wall (it opens only when its guard falls): the witch cannot pass it in the walk grid.
		info.walls.append(_box_rect(xf, Vector3(door_node.door_size.x + 0.6, 1.0, 0.5)))
		var toward: Vector3 = xf.basis * Vector3(0, 0, 1.8)
		door.front = door.pos + Vector2(toward.x, toward.z)
		if guards.has(door_node.slot):
			door.has_guard = true
			door.guard_pos = guards[door_node.slot]
			door.guard_body = guard_bodies[door_node.slot]
		info.doors.append(door)
	for node: Node in section.find_all(GatheringSpot):
		var spot_node := node as GatheringSpot
		var origin: Vector3 = _local(spot_node, section).origin
		var spot := Slot.new()
		spot.path = section.get_path_to(spot_node)
		spot.pos = Vector2(origin.x, origin.z)
		spot.flag = spot_node.is_in_group(&"well_candidate")
		spot.always = spot_node.is_in_group(&"feature_gather")
		info.spots.append(spot)
	for node: Node in section.find_all(CosmeticSlot):
		var slot_node := node as CosmeticSlot
		var at: Vector3 = _local(slot_node, section).origin
		var cosmetic := CosmeticSlotInfo.new()
		cosmetic.path = section.get_path_to(slot_node)
		cosmetic.pos = Vector2(at.x, at.z)
		cosmetic.placement = int(slot_node.placement)
		cosmetic.max_size = int(slot_node.max_size)
		cosmetic.fill_chance = slot_node.fill_chance
		info.cosmetics.append(cosmetic)
	for node: Node in section.find_all(SceneryPiece):
		var piece := node as SceneryPiece
		if piece.prop != null and piece.prop.is_solid():
			_add_solid(info, section, piece, piece.prop.foot_box(Vector2.ZERO))
	for node: Node in section.find_all(SolidFoot):
		_add_solid(info, section, node as Node3D, (node as SolidFoot).local_box())
	for node: Node in section.find_all(Pentagram):
		var at: Vector3 = _local(node as Node3D, section).origin
		info.pentagrams += 1
		info.pentagram = Vector2(at.x, at.z)
	for node: Node in section.find_all(FeatureSpot):
		var origin: Vector3 = _local(node as Node3D, section).origin
		info.has_feature = true
		info.feature = Vector2(origin.x, origin.z)
	var spawn_node: Node3D = section.get_node_or_null(NodePath("Spawn")) as Node3D
	if spawn_node != null:
		var origin: Vector3 = _local(spawn_node, section).origin
		info.has_spawn = true
		info.spawn = Vector2(origin.x, origin.z)
	return info


static func _add_solid(info: SectionInfo, section: RoomSection, node: Node3D, box: Rect2) -> void:
	var at: Vector3 = _local(node, section).origin
	var solid := Solid.new()
	solid.path = section.get_path_to(node)
	solid.box = Rect2(box.position + Vector2(at.x, at.z), box.size)
	info.solids.append(solid)


## The floors of [param info] grown by [param margin], cut off along each socket's line: the neighbour starts there.
static func _claims(info: SectionInfo, margin: float) -> Array[Rect2]:
	var found: Array[Rect2] = []
	for rect: Rect2 in info.floors:
		var low: Vector2 = rect.position - Vector2.ONE * margin
		var high: Vector2 = rect.end + Vector2.ONE * margin
		for socket: Socket in info.sockets:
			match socket.dir:
				Dir.NORTH:
					low.y = maxf(low.y, socket.pos.y)
				Dir.EAST:
					high.x = minf(high.x, socket.pos.x)
				Dir.SOUTH:
					high.y = minf(high.y, socket.pos.y)
				_:
					low.x = maxf(low.x, socket.pos.x)
		found.append(Rect2(low, high - low))
	return found


## The transform of [param node] in the frame of [param root] (works while the nodes are out of the tree).
static func _local(node: Node3D, root: Node3D) -> Transform3D:
	var xf: Transform3D = Transform3D.IDENTITY
	var cursor: Node = node
	while cursor != null and cursor != root:
		if cursor is Node3D:
			xf = (cursor as Node3D).transform * xf
		cursor = cursor.get_parent()
	return xf


## The ground-plane bounds of a box of [param size] (x, y, z) placed by [param xf].
static func _box_rect(xf: Transform3D, size: Vector3) -> Rect2:
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for sx: float in [-0.5, 0.5]:
		for sz: float in [-0.5, 0.5]:
			var corner: Vector3 = xf * Vector3(size.x * sx, 0, size.z * sz)
			low = Vector2(minf(low.x, corner.x), minf(low.y, corner.z))
			high = Vector2(maxf(high.x, corner.x), maxf(high.y, corner.z))
	return Rect2(low, high - low)
