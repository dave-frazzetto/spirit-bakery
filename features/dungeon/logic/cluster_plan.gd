class_name ClusterPlan
extends RefCounted
## Node-free rule of the floor's clusters ([ClusterField]): groups of small drawings, more of them beside walls and edges,
## on the floor only and clear of everything named. Rects and points are on the ground in world x, z (Rect2 y = world z).
## The same input and seed always give the same places.

## Places tried for each group before it is given up.
const TRIES := 24
## Metres a drawing's foot keeps from walls and from the end of the floor.
const MARGIN := 0.22


class Placement:
	extends RefCounted
	var at: Vector2
	## Index into the set's stones when [member stone], else into its pieces.
	var piece: int = 0
	var stone: bool = false
	## The group it belongs to, counted from 0.
	var group: int = 0


## [param blocked] are rects nothing stands on (walls, the ways to the doors); [param clear] are circles to stay out of
## (x, y = world z, z = radius). [param plants] and [param stones] are how many drawings of each there are.
static func plan(floors: Array[Rect2], blocked: Array[Rect2], clear: Array[Vector3], rules: ClusterSet, plants: int,
		stones: int, seed_value: int) -> Array[Placement]:
	var placed: Array[Placement] = []
	var area: float = 0.0
	for rect: Rect2 in floors:
		area += rect.get_area()
	if rules == null or plants <= 0 or area <= 0.0:
		return placed
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:clusters" % seed_value)
	var wanted: int = roundi(area / 10.0 * rules.groups_per_10_square_metres)
	# Grown once here: thousands of points are tried against them. The places so far are kept by square, so only the
	# near ones are compared.
	var grown: Array[Rect2] = []
	for rect: Rect2 in blocked:
		grown.append(rect.grow(MARGIN))
	var beside_rects: Array[Rect2] = []
	for rect: Rect2 in blocked:
		beside_rects.append(rect.grow(rules.edge_reach))
	var near: Dictionary[Vector2i, PackedVector2Array] = {}
	var starts: Array[Vector2] = []
	for group: int in wanted:
		var beside: bool = rng.randf() < rules.edge_share
		for attempt: int in TRIES:
			var at: Vector2 = _point(floors, area, rng)
			if not _free(at, floors, grown, clear) or _crowded(at, starts, rules.group_spacing) \
					or beside and not _beside(at, floors, beside_rects, rules.edge_reach):
				continue
			starts.append(at)
			_grow(placed, near, at, starts.size() - 1, floors, grown, clear, rules, plants, stones, rng)
			break
	return placed


static func _grow(placed: Array[Placement], near: Dictionary[Vector2i, PackedVector2Array], start: Vector2, group: int,
		floors: Array[Rect2], blocked: Array[Rect2],
		clear: Array[Vector3], rules: ClusterSet, plants: int, stones: int, rng: RandomNumberGenerator) -> void:
	var main: int = rng.randi_range(0, plants - 1)
	var size: int = rng.randi_range(rules.group_size.x, maxi(rules.group_size.x, rules.group_size.y))
	var stone_at: int = rng.randi_range(1, maxi(1, size - 1)) if stones > 0 and rng.randf() < rules.stone_chance else -1
	for i: int in size:
		for attempt: int in TRIES:
			var at: Vector2 = start
			if i > 0:
				# Squeezed north to south, as the camera sees the floor.
				at += Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(rules.piece_spacing, rules.group_radius) \
						* Vector2(1.0, 0.75)
			if not _free(at, floors, blocked, clear) or _taken(at, near, rules.piece_spacing):
				continue
			var placement := Placement.new()
			placement.at = at
			placement.group = group
			placement.stone = i == stone_at
			if placement.stone:
				placement.piece = rng.randi_range(0, stones - 1)
			else:
				placement.piece = main if i == 0 or rng.randf() < rules.same_share else rng.randi_range(0, plants - 1)
			placed.append(placement)
			var square := Vector2i((at / rules.piece_spacing).floor()) if rules.piece_spacing > 0.0 else Vector2i.ZERO
			var there: PackedVector2Array = near.get(square, PackedVector2Array())
			there.append(at)
			near[square] = there
			break


## A point anywhere on [param floors], each rect as likely as it is large.
static func _point(floors: Array[Rect2], area: float, rng: RandomNumberGenerator) -> Vector2:
	var roll: float = rng.randf() * area
	var rect: Rect2 = floors[-1]
	for candidate: Rect2 in floors:
		roll -= candidate.get_area()
		if roll <= 0.0:
			rect = candidate
			break
	return rect.position + Vector2(rng.randf(), rng.randf()) * rect.size


static func _on_floor(at: Vector2, floors: Array[Rect2]) -> bool:
	for rect: Rect2 in floors:
		if rect.has_point(at):
			return true
	return false


## True when one of [param others] is nearer than [param spacing].
static func _crowded(at: Vector2, others: Array[Vector2], spacing: float) -> bool:
	for other: Vector2 in others:
		if other.distance_to(at) < spacing:
			return true
	return false


## The same for the drawings placed so far, kept by squares of [param spacing].
static func _taken(at: Vector2, near: Dictionary[Vector2i, PackedVector2Array], spacing: float) -> bool:
	if spacing <= 0.0:
		return false
	var square := Vector2i((at / spacing).floor())
	for x: int in range(square.x - 1, square.x + 2):
		for y: int in range(square.y - 1, square.y + 2):
			for other: Vector2 in near.get(Vector2i(x, y), PackedVector2Array()):
				if other.distance_to(at) < spacing:
					return true
	return false


## [param blocked] already grown by [constant MARGIN].
static func _free(at: Vector2, floors: Array[Rect2], blocked: Array[Rect2], clear: Array[Vector3]) -> bool:
	# The four points round it, so a seam between two floor rects is no edge.
	if not (_on_floor(at + Vector2(-MARGIN, 0.0), floors) and _on_floor(at + Vector2(MARGIN, 0.0), floors) \
			and _on_floor(at + Vector2(0.0, -MARGIN), floors) and _on_floor(at + Vector2(0.0, MARGIN), floors)):
		return false
	if _on_floor(at, blocked):
		return false
	for circle: Vector3 in clear:
		if at.distance_to(Vector2(circle.x, circle.y)) < circle.z:
			return false
	return true


## [param blocked] already grown by [param reach].
static func _beside(at: Vector2, floors: Array[Rect2], blocked: Array[Rect2], reach: float) -> bool:
	return _on_floor(at, blocked) or not (_on_floor(at + Vector2(-reach, 0.0), floors)
			and _on_floor(at + Vector2(reach, 0.0), floors) and _on_floor(at + Vector2(0.0, -reach), floors)
			and _on_floor(at + Vector2(0.0, reach), floors))
