class_name RoundFloor
extends RefCounted
## Node-free shape of a round floor ([RoundArena]). What is walked and planned on stays a set of rects on the 1 m grid, like
## every floor: rows that cover the circle ([method strips]) and wall blocks that fill the corners of those rows
## ([method wall_blocks]). What is drawn follows the circle itself: the ground is cut along [method outline], and the lip,
## the band of soil, the fog and the far wall row are laid along its arcs. Points are world x/z (Vector2 y = world z,
## the camera's side is +y). The way in is on the side of the camera (south), as wide as the corridor that ends there.

## Metres the drawn edge lies inside the rows, so its ragged lip never hangs over their steps.
const EDGE_IN := 0.3
## Metres of wall between the drawn edge and the ground the witch can reach, as at every other floor edge.
const WALL := 0.5
## Metres of arc per straight piece of the drawn edge.
const STEP := 0.125
## Height of a row of wall blocks.
const WALL_ROW := 0.5
## Degrees from due south up to which the edge is the open drop towards the camera; past them it sinks into fog.
const NEAR_DEGREES := 58.0
## Degrees from due north up to which the far wall row stands on the edge.
const FAR_DEGREES := 78.0

var centre: Vector2 = Vector2.ZERO
## Metres from the middle to the outermost row's end: a whole number.
var radius: float = 14.0
## Half the width of the way in.
var opening: float = 3.0


static func make(p_centre: Vector2, p_radius: float, p_opening: float) -> RoundFloor:
	var made := RoundFloor.new()
	made.centre = p_centre
	made.radius = p_radius
	made.opening = p_opening
	return made


## Radius of the drawn edge, and of the wall that stops the witch.
func edge_radius() -> float:
	return radius - EDGE_IN


func wall_radius() -> float:
	return edge_radius() - WALL


## The rows covering the circle, far to near; rows as wide as each other are one rect. They touch and never overlap.
func strips() -> Array[Rect2]:
	return _rows(radius, 1.0, true)


## Rows that lie wholly inside the drawn edge: what is under the floor (the cliff) must not stand out of it.
func inner_strips() -> Array[Rect2]:
	return _rows(edge_radius() - 0.1, 0.5, false)


func _rows(of: float, step: float, cover: bool) -> Array[Rect2]:
	var found: Array[Rect2] = []
	var count: int = floori(of / step + 0.001)
	for row: int in range(-count, count):
		var top: float = row * step
		var nearest: float = minf(absf(top), absf(top + step))
		var farthest: float = maxf(absf(top), absf(top + step))
		var half: float = sqrt(maxf(of * of - (nearest * nearest if cover else farthest * farthest), 0.0))
		if cover:
			half = ceilf(half - 0.001)
		if half <= 0.0:
			continue
		var rect := Rect2(centre + Vector2(-half, top), Vector2(half * 2.0, step))
		if not found.is_empty() and is_equal_approx(found[-1].size.x, rect.size.x):
			found[-1] = found[-1].merge(rect)
		else:
			found.append(rect)
	return found


## The wall blocks on the rows, each inside one of [method strips]: everything outside [method wall_radius] but the way in.
func wall_blocks() -> Array[Rect2]:
	var found: Array[Rect2] = []
	var inner: float = wall_radius()
	for strip: Rect2 in strips():
		var half: float = strip.size.x * 0.5
		for row: int in roundi(strip.size.y / WALL_ROW):
			var top: float = strip.position.y - centre.y + row * WALL_ROW
			var nearest: float = minf(absf(top), absf(top + WALL_ROW))
			var from: float = ceilf(sqrt(maxf(inner * inner - nearest * nearest, 0.0)) * 4.0) / 4.0
			if top > 0.0:
				from = maxf(from, opening - WALL)
			if from <= 0.0:
				found.append(Rect2(centre + Vector2(-half, top), Vector2(half * 2.0, WALL_ROW)))
				continue
			for left: bool in [true, false]:
				var block := Rect2(centre + Vector2(-half if left else from, top), Vector2(half - from, WALL_ROW))
				# Blocks right above each other and as wide are one.
				var same: int = found.find_custom(func(other: Rect2) -> bool:
						return is_equal_approx(other.end.y, block.position.y) and is_equal_approx(other.position.x, block.position.x) \
								and is_equal_approx(other.size.x, block.size.x) and strip.encloses(other))
				if same >= 0:
					found[same] = found[same].merge(block)
				else:
					found.append(block)
	return found


## The point of the drawn edge at [param angle] (radians from due south, positive to the right), moved [param inward].
func at(angle: float, inward: float = 0.0) -> Vector2:
	return centre + Vector2(sin(angle), cos(angle)) * (edge_radius() - inward)


## Where the way in cuts the drawn edge, in radians from due south.
func opening_angle() -> float:
	return asin(clampf(opening / edge_radius(), 0.0, 1.0))


## The drawn floor's border: the circle, and the way in out to the rows' end.
func outline() -> PackedVector2Array:
	var points := PackedVector2Array()
	var from: float = opening_angle()
	var count: int = ceili((TAU - from * 2.0) * edge_radius() / STEP)
	for i: int in count + 1:
		points.append(at(from + (TAU - from * 2.0) * i / count))
	if opening > 0.0:
		points.append(centre + Vector2(-opening, radius))
		points.append(centre + Vector2(opening, radius))
	return points


## The part of the way in that lies outside the circle.
func threshold() -> Rect2:
	return Rect2(centre + Vector2(-opening, 0.0), Vector2(opening * 2.0, radius))


## The two arcs open to the camera, as (from, to) in radians from due south: left and right of the way in.
func near_arcs() -> Array[Vector2]:
	var last: float = deg_to_rad(NEAR_DEGREES)
	var first: float = opening_angle()
	return [Vector2(-last, -first), Vector2(first, last)]


## The arc sinking into fog, from the right end of the open drop round the far side to its left end.
func fogged_arc() -> Vector2:
	var last: float = deg_to_rad(NEAR_DEGREES)
	return Vector2(last, TAU - last)


## Depth (world z) of the drawn edge on the camera's side at [param x].
func near_z(x: float) -> float:
	var off: float = x - centre.x
	return centre.y + sqrt(maxf(edge_radius() * edge_radius() - off * off, 0.0))


## Metres from [param point] to the fogged border: the arc, and the sides of the way in.
func to_fog(point: Vector2) -> float:
	var off: Vector2 = point - centre
	var angle: float = absf(atan2(off.x, off.y))
	var last: float = deg_to_rad(NEAR_DEGREES)
	var best: float = absf(off.length() - edge_radius()) if angle >= last \
			else minf(point.distance_to(at(last)), point.distance_to(at(-last)))
	for side: float in [-1.0, 1.0]:
		var top := Vector2(side * opening, sqrt(edge_radius() * edge_radius() - opening * opening))
		best = minf(best, off.distance_to(Vector2(top.x, clampf(off.y, top.y, radius))))
	return best


## Metres from [param point] to the drawn floor, 0 on it.
func off_floor(point: Vector2) -> float:
	var off: Vector2 = point - centre
	var way: float = Vector2(maxf(absf(off.x) - opening, 0.0), maxf(maxf(-off.y, off.y - radius), 0.0)).length()
	return minf(maxf(off.length() - edge_radius(), 0.0), way)


## Where the pieces of the far wall row stand, as (x, z, whether a wide drawing fits): side by side where the edge runs
## across the view, one narrow piece every half metre where it runs away from the camera.
func far_places(wide_step: float) -> Array[Vector3]:
	var found: Array[Vector3] = []
	var in_wall: float = edge_radius() - WALL * 0.5
	for side: float in [-1.0, 1.0]:
		var angle: float = wide_step * 0.5 / in_wall if side > 0.0 else -wide_step * 0.5 / in_wall
		while absf(angle) < deg_to_rad(FAR_DEGREES):
			var wide: bool = absf(angle) < deg_to_rad(38.0)
			found.append(Vector3(centre.x + sin(angle) * in_wall, centre.y - cos(angle) * in_wall, 1.0 if wide else 0.0))
			angle += side * (wide_step * cos(angle) if wide else 0.5) / in_wall
	return found
