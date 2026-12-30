class_name TallGrassPlan
extends RefCounted
## Node-free rule of the patches of tall grass ([TallGrassSet], drawn by [ClusterField]): a few thick patches with low
## clusters round them, on the floor and well clear of everything that must stay in sight. Rects and points are on the ground
## in world x, z (Rect2 y = world z, the camera's side = +y). The same input and seed always give the same patches.

## Middles tried for each patch before it is given up.
const TRIES := 40
## The share of a patch's blades that must find a free place; else another middle is tried.
const LEAST_GROWN := 0.75


class Patch:
	extends RefCounted
	## Always free ground among the blades, where something can be hidden.
	var center: Vector2
	## Half its width and half its depth, in metres.
	var radii: Vector2
	## The tall drawings ([member ClusterPlan.Placement.piece] counts in [member TallGrassSet.pieces]) and the low ones
	## round them ([member ClusterSet.pieces]); [member ClusterPlan.Placement.group] is the patch.
	var blades: Array[ClusterPlan.Placement] = []
	var rim: Array[ClusterPlan.Placement] = []

	## True among the tall blades.
	func contains(at: Vector2) -> bool:
		return ((at - center) / radii).length() <= 1.0

	func bounds() -> Rect2:
		return Rect2(center - radii, radii * 2.0)


## [param walls] are only kept off by [member TallGrassSet.clear_edge]; [param things] and [param circles] (x, y = world z,
## z = radius) are what the blades must not cover. [param tall] and [param low] are how many drawings of each there are.
static func plan(floors: Array[Rect2], walls: Array[Rect2], things: Array[Rect2], circles: Array[Vector3], rules: TallGrassSet,
		tall: int, low: int, seed_value: int) -> Array[Patch]:
	var patches: Array[Patch] = []
	var area: float = 0.0
	for rect: Rect2 in floors:
		area += rect.get_area()
	if rules == null or tall <= 0 or area <= 0.0:
		return patches
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:tall_grass" % seed_value)
	var blocked: Array[Rect2] = []
	for wall: Rect2 in walls:
		blocked.append(wall.grow(rules.clear_edge))
	for thing: Rect2 in things:
		blocked.append(thing.grow_individual(rules.clear, rules.clear, rules.clear, rules.clear_camera_side))
	var wanted: int = clampi(roundi(area / 100.0 * rules.patches_per_100_square_metres), 1, rules.most_patches) \
			if rules.patches_per_100_square_metres > 0.0 and rules.most_patches > 0 else 0
	for i: int in wanted:
		for attempt: int in TRIES:
			var at: Vector2 = ClusterPlan.point_on(floors, area, rng)
			var width: float = rng.randf_range(rules.radius.x, maxf(rules.radius.x, rules.radius.y))
			if patches.any(func(other: Patch) -> bool: return other.center.distance_to(at) < rules.patch_spacing) \
					or not _free(at, floors, blocked, circles, rules):
				continue
			var patch: Patch = _grow(at, Vector2(width, width * rules.depth), patches.size(), floors, blocked, circles, rules, tall, rng)
			if patch == null:
				continue
			if low > 0:
				_grow_rim(patch, floors, blocked, circles, rules, low, rng)
			patches.append(patch)
			break
	return patches


## The blades of a patch in loose rows, or null when too many of them would have no place.
static func _grow(center: Vector2, radii: Vector2, group: int, floors: Array[Rect2], blocked: Array[Rect2],
		circles: Array[Vector3], rules: TallGrassSet, tall: int, rng: RandomNumberGenerator) -> Patch:
	var patch := Patch.new()
	patch.center = center
	patch.radii = radii
	var places: Array[Vector2] = _rows(radii, Vector2(rules.blade_spacing, rules.row_spacing), rng)
	var may_miss: int = floori(places.size() * (1.0 - LEAST_GROWN))
	for place: Vector2 in places:
		if _free(center + place, floors, blocked, circles, rules):
			patch.blades.append(_placement(center + place, rng.randi_range(0, tall - 1), group))
			continue
		may_miss -= 1
		if may_miss < 0:
			return null
	return patch if not patch.blades.is_empty() else null


static func _grow_rim(patch: Patch, floors: Array[Rect2], blocked: Array[Rect2], circles: Array[Vector3], rules: TallGrassSet,
		low: int, rng: RandomNumberGenerator) -> void:
	if rules.rim <= 0.0:
		return
	var outer: Vector2 = patch.radii + Vector2(rules.rim, rules.rim)
	for place: Vector2 in _rows(outer, Vector2.ONE * rules.rim_spacing, rng):
		var at: Vector2 = patch.center + place
		if patch.contains(at):
			continue
		# Where the line out from the middle leaves the blades and where it leaves the rim: 0 there, 1 here.
		var length: float = place.length()
		var out: float = inverse_lerp(length / (place / patch.radii).length(), length / (place / outer).length(), length)
		if rng.randf() < rules.rim_share * (1.0 - out) and _free(at, floors, blocked, circles, rules):
			patch.rim.append(_placement(at, rng.randi_range(0, low - 1), patch.blades[0].group))


## Points in rows inside an oval round the origin, every second row half a step aside, each a little off its place.
static func _rows(radii: Vector2, step: Vector2, rng: RandomNumberGenerator) -> Array[Vector2]:
	var points: Array[Vector2] = []
	var rows: int = floori(radii.y / step.y)
	var columns: int = floori(radii.x / step.x) + 1
	for row: int in range(-rows, rows + 1):
		for column: int in range(-columns, columns + 1):
			var at := Vector2((column + (0.5 if posmod(row, 2) == 1 else 0.0)) * step.x, row * step.y)
			at += Vector2(rng.randf_range(-0.25, 0.25), rng.randf_range(-0.25, 0.25)) * step
			if (at / radii).length() <= 1.0:
				points.append(at)
	return points


static func _placement(at: Vector2, piece: int, group: int) -> ClusterPlan.Placement:
	var placement := ClusterPlan.Placement.new()
	placement.at = at
	placement.piece = piece
	placement.group = group
	return placement


## [param blocked] already grown; the circles are grown here, stretched towards the camera.
static func _free(at: Vector2, floors: Array[Rect2], blocked: Array[Rect2], circles: Array[Vector3], rules: TallGrassSet) -> bool:
	if not ClusterPlan.on_floor(at, floors, rules.clear_edge):
		return false
	for rect: Rect2 in blocked:
		if rect.has_point(at):
			return false
	for circle: Vector3 in circles:
		var away: Vector2 = at - Vector2(circle.x, circle.y)
		if away.y > 0.0:
			away.y *= (circle.z + rules.clear) / (circle.z + maxf(rules.clear, rules.clear_camera_side))
		if away.length() < circle.z + rules.clear:
			return false
	return true
