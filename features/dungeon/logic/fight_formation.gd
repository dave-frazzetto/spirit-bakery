class_name FightFormation
extends RefCounted
## Node-free geometry of the fight line-up (QoL SDD: fight layout). Everything works on the ground plane:
## x is world x (screen left/right, the camera has no yaw) and the second coordinate is world z.
##
## Slot order of every offsets array: index 0 the witch, 1 Obi, 2.. the enemies in encounter order.

## The formations a fight can take, in the order the planner tries them: the two-row depth formation (enemies
## north of the party, the camera behind the party), its x-mirror, the old flat row, or nothing (nobody moves).
enum Variant { DEPTH, DEPTH_MIRRORED, ROW, NONE }

const WITCH_INDEX := 0
const OBI_INDEX := 1
const FIRST_ENEMY_INDEX := 2


## The floor (relative to the row's centre) the row needs: its x extent plus [param margin] on both sides,
## [param half_depth] + [param margin] in front and behind.
static func _x_footprint(offsets: Array[float], half_depth: float, margin: float) -> Rect2:
	if offsets.is_empty():
		return Rect2(-margin, -half_depth - margin, margin * 2.0, (half_depth + margin) * 2.0)
	var lo: float = offsets.min()
	var hi: float = offsets.max()
	return Rect2(lo - margin, -half_depth - margin, hi - lo + margin * 2.0, (half_depth + margin) * 2.0)


## True when [param area] lies on the walkable floor (covered by the union of [param walkable], sampled
## every [param sample_step] metres) and touches none of [param obstacles].
static func is_clear(area: Rect2, walkable: Array[Rect2], obstacles: Array[Rect2], sample_step: float = 0.5) -> bool:
	for block: Rect2 in obstacles:
		if area.intersects(block):
			return false
	var step: float = maxf(sample_step, 0.05)
	var nx: int = maxi(ceili(area.size.x / step), 1)
	var nz: int = maxi(ceili(area.size.y / step), 1)
	for ix: int in nx + 1:
		for iz: int in nz + 1:
			var p := area.position + Vector2(area.size.x * ix / nx, area.size.y * iz / nz)
			if not _on_floor(p, walkable):
				return false
	return true


## The centre closest to [param preferred] (searched on a grid of [param step] within [param radius]) where
## [param local_footprint] (relative to the centre) is clear and, when [param walker_from] is given, the
## straight glide from [param walker_from] to [code]centre + walker_offset[/code] crosses none of
## [param solids] (so the walker never passes through a wall into a section it cannot reach).
## [constant Vector2.INF] when there is none.
static func choose_anchor(preferred: Vector2, local_footprint: Rect2, walkable: Array[Rect2], obstacles: Array[Rect2],
		radius: float, step: float, walker_from: Vector2 = Vector2.INF, walker_offset: Vector2 = Vector2.ZERO,
		solids: Array[Rect2] = []) -> Vector2:
	var rects: Array[Rect2] = [local_footprint]
	return choose_anchor_union(preferred, rects, walkable, obstacles, radius, step, walker_from, walker_offset, solids)


## Like [method choose_anchor] for a footprint made of several rects (relative to the centre): every one must be
## clear. A depth formation's footprint is an L, so mirroring it changes which floor is needed.
static func choose_anchor_union(preferred: Vector2, local_rects: Array[Rect2], walkable: Array[Rect2],
		obstacles: Array[Rect2], radius: float, step: float, walker_from: Vector2 = Vector2.INF,
		walker_offset: Vector2 = Vector2.ZERO, solids: Array[Rect2] = []) -> Vector2:
	if local_rects.is_empty():
		return Vector2.INF
	if not _could_fit(local_rects, walkable):
		return Vector2.INF
	var s: float = maxf(step, 0.05)
	var n: int = ceili(radius / s)
	var candidates: Array[Vector2] = []
	for ix: int in range(-n, n + 1):
		for iz: int in range(-n, n + 1):
			var offset := Vector2(ix * s, iz * s)
			if offset.length() <= radius + 0.001:
				candidates.append(offset)
	candidates.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		var la: float = a.length_squared()
		var lb: float = b.length_squared()
		return la < lb if not is_equal_approx(la, lb) else (a.x < b.x if a.x != b.x else a.y < b.y))
	for offset: Vector2 in candidates:
		var centre: Vector2 = preferred + offset
		if not _union_clear(local_rects, centre, walkable, obstacles, s):
			continue
		if walker_from != Vector2.INF and not is_path_clear(walker_from, centre + walker_offset, solids):
			continue
		return centre
	return Vector2.INF


## True when every rect of [param local_rects] moved to [param centre] is clear (see [method is_clear]).
static func is_union_clear(local_rects: Array[Rect2], centre: Vector2, walkable: Array[Rect2],
		obstacles: Array[Rect2], sample_step: float = 0.5) -> bool:
	return _union_clear(local_rects, centre, walkable, obstacles, sample_step)


## True when the straight segment [param from] -> [param to] touches none of [param solids].
static func is_path_clear(from: Vector2, to: Vector2, solids: Array[Rect2]) -> bool:
	for rect: Rect2 in solids:
		if _segment_hits_rect(from, to, rect):
			return false
	return true


## How much the row must be widened so that neighbouring screen x positions in [param screen_xs] (one band
## of badges, any order) are at least [param min_gap] pixels apart. 1.0 when they already are.
static func spread_factor(screen_xs: Array[float], min_gap: float) -> float:
	if screen_xs.size() < 2:
		return 1.0
	var xs: Array[float] = screen_xs.duplicate()
	xs.sort()
	var smallest: float = INF
	for i: int in range(1, xs.size()):
		smallest = minf(smallest, xs[i] - xs[i - 1])
	if smallest >= min_gap:
		return 1.0
	return min_gap / maxf(smallest, 1.0)


## The row (0 front, 1 back) of the enemy at [param enemy_index] (encounter order) in a depth formation.
@warning_ignore("integer_division")
static func enemy_row(enemy_index: int) -> int:
	return enemy_index / 2


## The flat row as ground offsets (x, z = 0): Obi, then the witch, a gap of [param group_gap], then
## [param enemy_count] enemies [param enemy_spacing] apart, centred so the row's extremes are symmetric.
static func row_slot_offsets(enemy_count: int, ally_spacing: float, enemy_spacing: float, group_gap: float) -> Array[Vector2]:
	var raw: Array[float] = [0.0, -ally_spacing]
	for i: int in maxi(enemy_count, 0):
		raw.append(group_gap + enemy_spacing * i)
	var mid: float = (raw.min() + raw.max()) * 0.5
	var out: Array[Vector2] = []
	for x: float in raw:
		out.append(Vector2(x - mid, 0.0))
	return out


## The two-row depth formation as ground offsets (x, z), slot order as in [method row_slot_offsets]. The party stands on
## one line (Obi [param ally_spacing] to the witch's left), the enemies north of it (smaller z): the front row
## [param party_gap] away, a back row [param row_gap] behind that. Front row first in encounter order, two
## to a row (1: one in front; 2: two in front; 3: two in front and one behind; 4: two and two); the back row is
## shifted half a step sideways so each rear enemy shows between or beside the front two. The whole thing is
## centred on (0, 0) by its bounding box. [param lateral_offset] is the sideways distance of the enemy rows from
## the witch; [param mirrored] negates every x (the exact mirror image).
static func depth_slot_offsets(enemy_count: int, ally_spacing: float, enemy_spacing: float, row_gap: float,
		party_gap: float, lateral_offset: float, mirrored: bool) -> Array[Vector2]:
	return depth_layout(enemy_count, ally_spacing, enemy_spacing, row_gap, party_gap, lateral_offset, mirrored).offsets


## [method depth_slot_offsets] plus the spawn places, as a dictionary [code]{offsets, places, row_split_z}[/code]
## in one shared centring. [code]places[/code] are the spots a mid-fight spawn may take, in preference order:
## the two front flanks, then the back places away from the front enemies; [code]row_split_z[/code] is the z
## between the front and the back row.
static func depth_layout(enemy_count: int, ally_spacing: float, enemy_spacing: float, row_gap: float,
		party_gap: float, lateral_offset: float, mirrored: bool) -> Dictionary:
	var flip: float = -1.0 if mirrored else 1.0
	var raw: Array[Vector2] = [Vector2.ZERO, Vector2(-ally_spacing, 0.0)]
	for i: int in maxi(enemy_count, 0):
		var row: int = i / 2
		var col: int = i % 2
		var in_row: int = mini(2, enemy_count - 2 * row)
		var x: float
		if row % 2 == 0:
			x = lateral_offset + (col - (in_row - 1) * 0.5) * enemy_spacing
		else:
			x = lateral_offset + col * enemy_spacing
		raw.append(Vector2(x, -(party_gap + row * row_gap)))
	var front_z: float = -party_gap
	var back_z: float = -(party_gap + row_gap)
	var raw_places: Array[Vector2] = [
		Vector2(lateral_offset - enemy_spacing * 0.5, front_z),
		Vector2(lateral_offset + enemy_spacing * 0.5, front_z),
		Vector2(lateral_offset + enemy_spacing, back_z),
		Vector2(lateral_offset - enemy_spacing, back_z),
		Vector2(lateral_offset, back_z),
	]
	# Centre the bounding box of the real slots (places follow the same shift).
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p: Vector2 in raw:
		lo = Vector2(minf(lo.x, flip * p.x), minf(lo.y, p.y))
		hi = Vector2(maxf(hi.x, flip * p.x), maxf(hi.y, p.y))
	var mid: Vector2 = (lo + hi) * 0.5
	var offsets: Array[Vector2] = []
	for p: Vector2 in raw:
		offsets.append(Vector2(flip * p.x, p.y) - mid)
	var places: Array[Vector2] = []
	for p: Vector2 in raw_places:
		places.append(Vector2(flip * p.x, p.y) - mid)
	return {
		"offsets": offsets,
		"places": places,
		"row_split_z": (front_z + back_z) * 0.5 - mid.y,
	}


## The floor (relative to the centre) a formation needs, as rects that must ALL be clear. A row is one rect (as
## [method footprint_rects]). A depth formation ([param depth] true) is an L: the party's rect, the enemy rows' rect
## and a bridge over the gap between them from the witch to the nearest front enemy, each padded by
## [param margin]; mirroring the formation therefore changes which floor must be clear.
static func footprint_rects(offsets: Array[Vector2], half_depth: float, margin: float, depth: bool) -> Array[Rect2]:
	var out: Array[Rect2] = []
	if not depth:
		var xs: Array[float] = []
		for o: Vector2 in offsets:
			xs.append(o.x)
		out.append(_x_footprint(xs, half_depth, margin))
		return out
	var party: Array[Vector2] = []
	var foes: Array[Vector2] = []
	for i: int in offsets.size():
		if i < FIRST_ENEMY_INDEX:
			party.append(offsets[i])
		else:
			foes.append(offsets[i])
	out.append(_padded_bounds(party, half_depth, margin))
	if foes.is_empty():
		return out
	out.append(_padded_bounds(foes, half_depth, margin))
	var witch: Vector2 = offsets[WITCH_INDEX]
	var front_z: float = -INF
	for f: Vector2 in foes:
		front_z = maxf(front_z, f.y)
	var nearest: Vector2 = Vector2.INF
	for f: Vector2 in foes:
		if is_equal_approx(f.y, front_z) and (nearest == Vector2.INF or absf(f.x - witch.x) < absf(nearest.x - witch.x)):
			nearest = f
	var x0: float = minf(witch.x, nearest.x) - margin
	var x1: float = maxf(witch.x, nearest.x) + margin
	var z0: float = front_z
	var z1: float = witch.y
	out.append(Rect2(x0, z0, x1 - x0, maxf(z1 - z0, 0.0)))
	return out


## First of [param candidates] (ground positions, in order) at least [param min_gap] (xz) from every
## [param occupied] position and, when it is in the other row from a standing one (rows are split at
## [param row_split_z]: smaller z is the back row), at least [param min_side] away sideways from it. -1 when none.
static func first_free_place(candidates: Array[Vector3], occupied: Array[Vector3], min_gap: float,
		row_split_z: float, min_side: float) -> int:
	for i: int in candidates.size():
		var c: Vector3 = candidates[i]
		var ok := true
		for o: Vector3 in occupied:
			var d := Vector2(c.x - o.x, c.z - o.z)
			if d.length() < min_gap - 0.001:
				ok = false
				break
			var other_row: bool = (c.z < row_split_z) != (o.z < row_split_z)
			if other_row and absf(d.x) < min_side - 0.001:
				ok = false
				break
		if ok:
			return i
	return -1


## Picks the formation for a fight: [constant Variant.DEPTH], then [constant Variant.DEPTH_MIRRORED], then
## [constant Variant.ROW] (each per [member FightLayoutSettings] switches); the first that fits the floor wins,
## else [constant Variant.NONE]. [param badge_spread] is an optional [code]Callable(variant, offsets, centre) -> float[/code]:
## a factor above 1 widens the formation (up to [member FightLayoutSettings.spread_iterations] times, the last
## fitting widening is kept; one that would move an enemy who stays put is not). Spacings, row and party gaps scale by
## the request's boss size.
static func plan(request: FightPlanRequest, badge_spread: Callable = Callable()) -> FightPlan:
	var s: FightLayoutSettings = request.settings if request.settings != null else FightLayoutSettings.new()
	var variants: Array[int] = []
	if s.depth_enabled:
		variants.append(Variant.DEPTH)
		if s.try_mirrored:
			variants.append(Variant.DEPTH_MIRRORED)
	variants.append(Variant.ROW)
	for variant: int in variants:
		var fitted: FightPlan = _plan_variant(request, s, variant, badge_spread)
		if fitted != null:
			return fitted
	var none := FightPlan.new()
	none.variant = Variant.NONE
	return none


static func _plan_variant(request: FightPlanRequest, s: FightLayoutSettings, variant: int,
		badge_spread: Callable) -> FightPlan:
	var depth: bool = variant != Variant.ROW
	var scale := 1.0
	var fitted: FightPlan = null
	var size: float = request.size_scale
	var stays: bool = request.enemy_stays_at != Vector2.INF and request.enemy_count > 0
	for attempt: int in s.spread_iterations + 1:
		var offsets: Array[Vector2]
		var places: Array[Vector2] = []
		var split := 0.0
		# Who stays put is not pushed away: a wider formation round him only stands wider side by side.
		var gap_scale: float = 1.0 if stays else scale
		if depth:
			var layout: Dictionary = depth_layout(request.enemy_count, s.ally_spacing * scale,
					s.depth_enemy_spacing * size * scale, s.depth_row_gap * size * gap_scale, s.depth_party_gap * size * gap_scale,
					s.depth_lateral_offset, variant == Variant.DEPTH_MIRRORED)
			offsets = layout["offsets"]
			places = layout["places"]
			split = layout["row_split_z"]
		else:
			offsets = row_slot_offsets(request.enemy_count, s.ally_spacing * scale,
					s.enemy_spacing * size * scale, s.group_gap)
		var preferred: Vector2 = request.preferred
		if stays:
			preferred = request.enemy_stays_at - offsets[FIRST_ENEMY_INDEX]
		var centre: Vector2 = _clear_centre(request, preferred, s, offsets, depth)
		if centre == Vector2.INF or (stays and fitted != null and not centre.is_equal_approx(preferred)):
			break
		var p := FightPlan.new()
		p.variant = variant
		p.centre = centre
		p.offsets = offsets
		p.places = places
		p.row_split_z = split
		p.spacing_scale = scale
		fitted = p
		if attempt == s.spread_iterations or not badge_spread.is_valid():
			break
		var factor: float = badge_spread.call(variant, offsets, centre)
		if factor <= 1.0:
			break
		scale *= factor * 1.05
	return fitted


static func _clear_centre(request: FightPlanRequest, preferred: Vector2, s: FightLayoutSettings, offsets: Array[Vector2],
		depth: bool) -> Vector2:
	for margin: float in [s.comfort_margin, s.min_margin]:
		var rects: Array[Rect2] = footprint_rects(offsets, s.half_depth, margin, depth)
		var centre: Vector2 = choose_anchor_union(preferred, rects, request.walkable, request.obstacles,
				s.search_radius, s.search_step, request.witch_xz, offsets[WITCH_INDEX], request.solids)
		if centre != Vector2.INF:
			return centre
	return Vector2.INF


static func _padded_bounds(points: Array[Vector2], half_depth: float, margin: float) -> Rect2:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p: Vector2 in points:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
	return Rect2(lo.x - margin, lo.y - half_depth - margin, hi.x - lo.x + margin * 2.0,
			hi.y - lo.y + (half_depth + margin) * 2.0)


## Cheap early-out: false when the footprint's overall bounds are larger than the walkable floor's bounds.
static func _could_fit(local_rects: Array[Rect2], walkable: Array[Rect2]) -> bool:
	if walkable.is_empty():
		return false
	var fb: Rect2 = local_rects[0]
	for r: Rect2 in local_rects:
		fb = fb.merge(r)
	var wb: Rect2 = walkable[0]
	for r: Rect2 in walkable:
		wb = wb.merge(r)
	return fb.size.x <= wb.size.x + 0.01 and fb.size.y <= wb.size.y + 0.01


static func _union_clear(local_rects: Array[Rect2], centre: Vector2, walkable: Array[Rect2],
		obstacles: Array[Rect2], step: float) -> bool:
	var moved: Array[Rect2] = []
	for r: Rect2 in local_rects:
		moved.append(Rect2(r.position + centre, r.size))
	for area: Rect2 in moved:
		for block: Rect2 in obstacles:
			if area.intersects(block):
				return false
	for area: Rect2 in moved:
		if not is_clear(area, walkable, [] as Array[Rect2], step):
			return false
	return true


static func _segment_hits_rect(a: Vector2, b: Vector2, rect: Rect2) -> bool:
	if rect.has_point(a) or rect.has_point(b):
		return true
	var corners: Array[Vector2] = [rect.position, Vector2(rect.end.x, rect.position.y), rect.end,
		Vector2(rect.position.x, rect.end.y)]
	for i: int in 4:
		if Geometry2D.segment_intersects_segment(a, b, corners[i], corners[(i + 1) % 4]) != null:
			return true
	return false


static func _on_floor(p: Vector2, walkable: Array[Rect2]) -> bool:
	for rect: Rect2 in walkable:
		# Inclusive edges: neighbouring patches that just touch count as one floor.
		if p.x >= rect.position.x - 0.001 and p.x <= rect.end.x + 0.001 \
				and p.y >= rect.position.y - 0.001 and p.y <= rect.end.y + 0.001:
			return true
	return false
