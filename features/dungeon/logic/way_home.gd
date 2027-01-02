class_name WayHome
extends RefCounted
## The rules of the small pentagram where the witch arrives ([member DungeonSettings.way_home_from_level]), which takes her
## home with everything (ADR a-small-pentagram-at-the-entrance-of-rooms-2-to-6-takes-the-witch-home). Node-free: which
## rooms have one, when a press counts, and the ground it needs.

## Half the drawing, in metres.
const RADIUS := 1.0
## Metres from its middle that stay free of walls, drawings, grass and the edge of the floor.
const GROUND_CLEAR := 1.3
## Metres from its middle to the middle of anything that is used or fought: gates, spots, enemies, features.
const THING_CLEAR := 2.0
## Metres from its middle to a cosmetic slot: a wide prop, moved aside as far as it may be, still leaves the drawing free.
const SLOT_CLEAR := 2.4
const _SIDES := 16

## The interact action has been let go since she could last act, so a press that began before (skipping a line, going
## through a gate, closing the question) never counts.
var _let_go: bool = false


## True when the room of [param node] has one: from the settings' map level on, never the final room, whose own pentagram is there.
static func is_in(node: MapNodeData, settings: DungeonSettings) -> bool:
	return node != null and settings != null and not node.is_final and node.level >= settings.way_home_from_level


## She may act again (a room was entered, an overlay closed): the next press must be a fresh one.
func rest() -> void:
	_let_go = false


## Every step while exploring. [param held]: the interact action is down.
func tick(held: bool) -> void:
	_let_go = _let_go or not held


## A press counts now: outside fights and the grace after arriving or after a fight, and a fresh one.
func is_ready(rules: RoomRules) -> bool:
	return _let_go and can_use(rules)


static func can_use(rules: RoomRules) -> bool:
	return rules != null and not rules.is_fight_active() and not rules.is_in_grace()


## What is in its way at [param at]; empty = nothing. [param things]: the middles of what is used or fought.
## [param covers]: the ground under everything else that stands or lies there.
static func problems(at: Vector2, floors: Array[Rect2], walls: Array[Rect2], things: Array[Vector2],
		covers: Array[Rect2] = []) -> Array[String]:
	var out: Array[String] = []
	for i: int in _SIDES:
		var edge: Vector2 = at + Vector2.from_angle(TAU * i / _SIDES) * GROUND_CLEAR
		if not floors.any(func(rect: Rect2) -> bool: return rect.grow(0.001).has_point(edge)):
			out.append("the way home at %s reaches over the edge of the floor" % at)
			break
	for wall: Rect2 in walls:
		if _distance(wall, at) < GROUND_CLEAR:
			out.append("a wall at %s is too close to the way home at the spawn" % wall.get_center())
	for thing: Vector2 in things:
		if thing.distance_to(at) < THING_CLEAR:
			out.append("something at %s is too close to the way home at the spawn" % thing)
	for cover: Rect2 in covers:
		if _distance(cover, at) < GROUND_CLEAR:
			out.append("a drawing at %s is too close to the way home at the spawn" % cover.get_center())
	return out


static func _distance(rect: Rect2, at: Vector2) -> float:
	return at.distance_to(at.clamp(rect.position, rect.end))
