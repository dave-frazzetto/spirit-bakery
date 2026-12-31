class_name RoomPlan
extends RefCounted
## What [RoomGenerator] decided for one room, as plain data: which sections stand where, which door has which slot,
## which optional enemies and gathering spots stay, and which encounters they get. [RoomAssembler] turns it into a
## [RoomLayout]; [RoomPlanCheck] proves it is playable first. Positions are integer metres (a section's offset).

class Placed:
	extends RefCounted
	var info: SectionInfo
	var offset: Vector2 = Vector2.ZERO
	## Index of the section this one was joined to (-1 for the entry).
	var parent: int = -1
	## Sections between the entry and this one along the way (the entry is 0).
	var depth: int = 0
	## The leg that placed it (-1 for the entry).
	var leg: int = -1
	## Per socket: joined to a neighbour (an unjoined socket is plugged with a wall).
	var used: Array[bool] = []

	func world(local: Vector2) -> Vector2:
		return offset + local

var seed_value: int = 0
var level: int = 1
## Which biome the room is in ([RoomPlanner] asks [DungeonBiomes]): decides its decorations and its find, nothing else.
var biome: DungeonBiome.Kind = DungeonBiome.Kind.FOREST
var perk: bool = false
## The node's [enum MapNodeData.Kind]: which scenario of the generation settings ruled the room.
var kind: int = 0
## The stage's cosmetic density (scales the chance of every cosmetic slot).
var cosmetic_density: float = 1.0
## The final room: its way ends in the one boss section (no other room holds it).
var final: bool = false
var door_count: int = 0
## Fights of the room: all guards as one plus the optional enemies.
var fights: int = 1
var placed: Array[Placed] = []
var spawn: Vector2 = Vector2.ZERO
var feature_index: int = -1
## The miniboss room: its way ends in one den section holding the hard extra fight (no other room holds a den).
var den: bool = false
## The den section of a miniboss room (-1 in every other room).
var miniboss_index: int = -1
## The hard fight of the den: a pick of the encounter ramp (null elsewhere).
var miniboss_encounter: EncounterData
## The boss section of the final room (-1 in every other room).
var boss_index: int = -1
## The boss fight of the final room: the one its boss section names (null elsewhere).
var boss_encounter: EncounterData
## (section, door index in its info) -> exit door slot of the node.
var door_slots: Dictionary[Vector2i, int] = {}
## (section, door index) -> the guard's encounter.
var guard_encounters: Dictionary[Vector2i, EncounterData] = {}
## (section, optional index) -> the encounter of an optional enemy that stays. Others are removed.
var optional_picks: Dictionary[Vector2i, EncounterData] = {}
## (section, spot index) -> kept gathering spots, the well's place included (the others are removed).
var kept_spots: Dictionary[Vector2i, bool] = {}
## (section, spot index) -> how often a kept gathering spot can be used, one ingredient each time (the well has none).
var spot_uses: Dictionary[Vector2i, int] = {}
## How many ingredients the room's table wants from all its spots together.
var gather_total: int = 0
## The gathering spot a sacrificial well replaces, (-1, -1) for no well.
var well: Vector2i = Vector2i(-1, -1)
## (section, cosmetic slot index) -> the prop a slot got; the other cosmetic slots stay empty. Looks, and a
## small box at the foot of the solid ones ([SolidPropCheck]).
var cosmetics: Dictionary[Vector2i, CosmeticPicker.Pick] = {}
## The walk-in find of the room ([FindPicker]), null for none. Looks, and a few small boxes.
var find: FindPicker.Pick
## Per leg: {"kind": String, "blocker": bool}; what the generator planned (kept for debugging and tests).
var legs: Array[Dictionary] = []


func world_floors() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for p: Placed in placed:
		for rect: Rect2 in p.info.floors:
			out.append(Rect2(rect.position + p.offset, rect.size))
	return out


## The collision boxes of the room's find (none without one).
func find_boxes() -> Array[Rect2]:
	return find.boxes() if find != null else ([] as Array[Rect2])


## Walls of every section plus the plugs of the sockets nothing joined.
func world_walls() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for p: Placed in placed:
		for rect: Rect2 in p.info.walls:
			out.append(Rect2(rect.position + p.offset, rect.size))
	out.append_array(cap_rects())
	return out


## The wall plugging each socket that nothing joined, in room coordinates (stands inside its section's footprint).
func cap_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for p: Placed in placed:
		for j: int in p.info.sockets.size():
			if not p.used[j]:
				out.append(cap_rect(p.world(p.info.sockets[j].pos), p.info.sockets[j].dir, p.info.sockets[j].width))
	return out


static func cap_rect(pos: Vector2, dir: int, width: int) -> Rect2:
	var thick: float = SectionInfo.HALF_WALL * 2.0
	match dir:
		SectionInfo.Dir.NORTH:
			return Rect2(pos.x - width * 0.5, pos.y, width, thick)
		SectionInfo.Dir.SOUTH:
			return Rect2(pos.x - width * 0.5, pos.y - thick, width, thick)
		SectionInfo.Dir.EAST:
			return Rect2(pos.x - thick, pos.y - width * 0.5, thick, width)
		_:
			return Rect2(pos.x, pos.y - width * 0.5, thick, width)


## Where the gathering spot [param key] (section, spot index) stands, in room coordinates.
func spot_position(key: Vector2i) -> Vector2:
	return placed[key.x].world(placed[key.x].info.spots[key.y].pos)


## Ingredients of [member gather_total] the room has no spot for (0 in a room with enough places).
func gather_shortfall() -> int:
	var given: int = 0
	for key: Vector2i in spot_uses:
		given += spot_uses[key]
	return maxi(gather_total - given, 0)


func optional_count() -> int:
	return optional_picks.size()


## The sections on the way from the entry to section [param index] (including both ends).
func way_to(index: int) -> Array[int]:
	var out: Array[int] = []
	var cursor: int = index
	while cursor >= 0:
		out.push_front(cursor)
		cursor = placed[cursor].parent
	return out
