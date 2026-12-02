class_name FightFormation
extends RefCounted
## Node-free geometry of the fight line-up (QoL SDD: fight layout). Everything works on the ground plane:
## x is world x (screen left/right, the camera has no yaw) and the second coordinate is world z.
##
## Slot order of [method slot_offsets]: index 0 the witch, 1 Obi, 2.. the enemies in encounter order.

const WITCH_INDEX := 0
const OBI_INDEX := 1
const FIRST_ENEMY_INDEX := 2


## X offsets of every slot from the row's centre: Obi, then the witch, a gap of [param group_gap], then
## [param enemy_count] enemies [param enemy_spacing] apart. Centred so the row's extremes are symmetric.
static func slot_offsets(enemy_count: int, ally_spacing: float, enemy_spacing: float, group_gap: float) -> Array[float]:
	var raw: Array[float] = [0.0, -ally_spacing]
	for i: int in maxi(enemy_count, 0):
		raw.append(group_gap + enemy_spacing * i)
	var lo: float = raw.min()
	var hi: float = raw.max()
	var mid: float = (lo + hi) * 0.5
	var out: Array[float] = []
	for x: float in raw:
		out.append(x - mid)
	return out


## The floor (relative to the row's centre) the row needs: its x extent plus [param margin] on both sides,
## [param half_depth] + [param margin] in front and behind.
static func footprint(offsets: Array[float], half_depth: float, margin: float) -> Rect2:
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
		if not is_clear(Rect2(local_footprint.position + centre, local_footprint.size), walkable, obstacles, s):
			continue
		if walker_from != Vector2.INF and not is_path_clear(walker_from, centre + walker_offset, solids):
			continue
		return centre
	return Vector2.INF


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
