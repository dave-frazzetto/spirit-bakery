class_name BadgeSlide
extends RefCounted
## Combat badges that would overlap on screen slide apart (SDD 9, D8). Node-free: items in, a target offset
## per item out; [BadgeSlider] keeps the eased offsets between frames.
##
## An item's rect hangs above its anchor ([member Item.below] false: bottom centre on the anchor) or below it
## (top centre on the anchor). Items are placed in priority order against the DISPLAYED rects (raw plus eased
## offset) of the ones placed before. An overlapped item tries to move straight away from its actor (up for
## above-badges, down for below) and sideways, the shortest free move that stays within the limits wins,
## vertical on a near tie. Two badges in one column that are far enough apart vertically do not move.
## Actors are solids: an item that asks for them ([member Item.avoids]) also slides clear of the actors of the others.


## What an item keeps clear of besides the other badges.
enum Avoid { NOTHING, PARTY, ACTORS }


## An actor's rect on the screen (pixels). [member party]: the witch and Obi.
class Solid extends RefCounted:
	var owner: int = 0
	var rect: Rect2 = Rect2()
	var party: bool = false

	static func make(p_owner: int, p_rect: Rect2, p_party: bool) -> Solid:
		var solid := Solid.new()
		solid.owner = p_owner
		solid.rect = p_rect
		solid.party = p_party
		return solid


class Item extends RefCounted:
	var id: int = 0
	## Screen anchor (pixels).
	var anchor: Vector2 = Vector2.ZERO
	var size: Vector2 = Vector2(200.0, 80.0)
	var below: bool = false
	## Lower value is placed first and keeps its place.
	var priority: int = 0
	## The actor this badge belongs to (a [Solid] of the same owner never blocks it); -1: the item id.
	var owner: int = -1
	## The solids this badge slides clear of.
	var avoids: int = Avoid.NOTHING

	static func make(p_id: int, p_anchor: Vector2, p_size: Vector2, p_below: bool, p_priority: int,
			p_owner: int = -1, p_avoids: int = Avoid.NOTHING) -> Item:
		var item := Item.new()
		item.id = p_id
		item.anchor = p_anchor
		item.size = p_size
		item.below = p_below
		item.priority = p_priority
		item.owner = p_id if p_owner == -1 else p_owner
		item.avoids = p_avoids
		return item


## Directions of a target offset, for the hysteresis.
const DIR_NONE := 0
const DIR_VERTICAL := 1
const DIR_LEFT := 2
const DIR_RIGHT := 3


static func rect_of(anchor: Vector2, size: Vector2, below: bool) -> Rect2:
	var top: float = anchor.y if below else anchor.y - size.y
	return Rect2(Vector2(anchor.x - size.x * 0.5, top), size)


static func is_finite_anchor(v: Vector2) -> bool:
	return is_finite(v.x) and is_finite(v.y)


## Target offset per item id. [param bounds] is the area a slid badge must stay inside (skipped for an item
## whose base rect is already outside it), [param gap] the free pixels wanted between two badges,
## [param max_shift] the longest slide. [param prev] maps an id to the offset it had last frame, used to keep
## the same direction while that stays valid. [param displayed] maps an id to the eased offset it shows now.
static func resolve(items: Array[Item], bounds: Rect2, gap: Vector2, max_shift: float, prev: Dictionary = {}, displayed: Dictionary = {},
		solids: Array[Solid] = []) -> Dictionary[int, Vector2]:
	var result: Dictionary[int, Vector2] = {}
	var ordered: Array[Item] = []
	for item: Item in items:
		if is_finite_anchor(item.anchor):
			ordered.append(item)
	ordered.sort_custom(func(a: Item, b: Item) -> bool:
		return a.id < b.id if a.priority == b.priority else a.priority < b.priority)
	var placed: Array[Rect2] = []
	for item: Item in ordered:
		var base: Rect2 = rect_of(item.anchor, item.size, item.below)
		var shown_off: Vector2 = displayed.get(item.id, Vector2.ZERO)
		var best: Vector2 = Vector2.ZERO
		var obstacles: Array[Rect2] = placed
		if item.avoids != Avoid.NOTHING:
			obstacles = placed.duplicate()
			for solid: Solid in solids:
				if solid.owner != item.owner and (solid.party or item.avoids == Avoid.ACTORS):
					obstacles.append(solid.rect)
		if _has_overlap(base, obstacles, gap):
			best = _choose(item, base, obstacles, bounds, gap, max_shift, prev.get(item.id, Vector2.ZERO))
		result[item.id] = best
		# Later items clear this one where it is shown now, so easing paths never cross it.
		var shown: Rect2 = Rect2(base.position + shown_off, base.size)
		var target: Rect2 = Rect2(base.position + best, base.size)
		placed.append(shown)
		if shown_off.distance_to(best) > 0.5:
			placed.append(target)
	return result


static func _has_overlap(rect: Rect2, placed: Array[Rect2], gap: Vector2) -> bool:
	return _first_overlap(rect, placed, gap).size != Vector2.ZERO


static func _first_overlap(rect: Rect2, placed: Array[Rect2], gap: Vector2) -> Rect2:
	var padded: Rect2 = rect.grow_individual(gap.x * 0.5, gap.y * 0.5, gap.x * 0.5, gap.y * 0.5)
	for other: Rect2 in placed:
		var padded_other: Rect2 = other.grow_individual(gap.x * 0.5, gap.y * 0.5, gap.x * 0.5, gap.y * 0.5)
		if padded.intersects(padded_other) and padded.intersection(padded_other).get_area() > 0.01:
			return other
	return Rect2()


static func _is_free(rect: Rect2, placed: Array[Rect2], bounds: Rect2, check_bounds: bool, gap: Vector2) -> bool:
	if check_bounds and not bounds.encloses(rect):
		return false
	return not _has_overlap(rect, placed, gap)


static func _choose(item: Item, base: Rect2, placed: Array[Rect2], bounds: Rect2, gap: Vector2, max_shift: float, previous: Vector2) -> Vector2:
	var check_bounds: bool = bounds.size != Vector2.ZERO and bounds.encloses(base)
	var candidates: Array[Vector2] = []
	var dirs: Array[int] = []
	var vertical_sign: float = 1.0 if item.below else -1.0
	# Vertical: clear every overlapped rect on the side away from the actor, then check freedom.
	var vy: float = 0.0
	for other: Rect2 in placed:
		if _overlaps(base, other, gap):
			if item.below:
				vy = maxf(vy, other.end.y + gap.y - base.position.y)
			else:
				vy = maxf(vy, base.end.y - (other.position.y - gap.y))
	if vy > 0.0:
		candidates.append(Vector2(0.0, vy * vertical_sign))
		dirs.append(DIR_VERTICAL)
	# Horizontal: clear the overlapped rects to the left or to the right.
	var left: float = 0.0
	var right: float = 0.0
	for other: Rect2 in placed:
		if _overlaps(base, other, gap):
			left = maxf(left, base.end.x - (other.position.x - gap.x))
			right = maxf(right, other.end.x + gap.x - base.position.x)
	if left > 0.0:
		candidates.append(Vector2(-left, 0.0))
		dirs.append(DIR_LEFT)
	if right > 0.0:
		candidates.append(Vector2(right, 0.0))
		dirs.append(DIR_RIGHT)
	var prev_dir: int = direction_of(previous)
	var valid: Array[int] = []
	for i: int in candidates.size():
		var off: Vector2 = candidates[i]
		if off.length() > max_shift:
			continue
		var moved := Rect2(base.position + off, base.size)
		if _is_free(moved, placed, bounds, check_bounds, gap):
			valid.append(i)
	if valid.is_empty():
		return Vector2.ZERO
	# Hysteresis: the direction used last frame wins while it is still valid.
	for i: int in valid:
		if prev_dir != DIR_NONE and dirs[i] == prev_dir:
			return candidates[i]
	var best_i: int = valid[0]
	for i: int in valid:
		var len_i: float = candidates[i].length()
		var len_best: float = candidates[best_i].length()
		if len_i < len_best - 1.0 or (absf(len_i - len_best) <= 1.0 and dirs[i] == DIR_VERTICAL and dirs[best_i] != DIR_VERTICAL):
			best_i = i
	return candidates[best_i]


static func _overlaps(a: Rect2, b: Rect2, gap: Vector2) -> bool:
	var pa: Rect2 = a.grow_individual(gap.x * 0.5, gap.y * 0.5, gap.x * 0.5, gap.y * 0.5)
	var pb: Rect2 = b.grow_individual(gap.x * 0.5, gap.y * 0.5, gap.x * 0.5, gap.y * 0.5)
	return pa.intersects(pb) and pa.intersection(pb).get_area() > 0.01


static func direction_of(offset: Vector2) -> int:
	if offset.length() < 0.5:
		return DIR_NONE
	if absf(offset.y) >= absf(offset.x):
		return DIR_VERTICAL
	return DIR_LEFT if offset.x < 0.0 else DIR_RIGHT


## Moves [param current] towards [param target] by an exponential ease of [param rate] per second. A delta
## of 0 or less leaves it unchanged (a peek never snaps); within 0.5 px it lands on the target.
static func ease_offset(current: Vector2, target: Vector2, delta: float, rate: float) -> Vector2:
	if delta <= 0.0:
		return current
	if current.distance_to(target) <= 0.5:
		return target
	var next: Vector2 = current.lerp(target, 1.0 - exp(-rate * delta))
	if next.distance_to(target) <= 0.5:
		return target
	return next
