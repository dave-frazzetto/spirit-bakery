class_name FightOcclusion
extends RefCounted
## Which props hide a fight actor from a set of cameras (SDD 9, D7). Node-free: the room hands over the
## cameras' positions, the actors' boxes and the props' boxes (each with its own transform), and gets back
## the indices of the props that block the view and should fade.
##
## Rules, each against a false positive: a prop is tested in its own local space (a rotated wall is not an
## inflated world box); a hit counts only when the sight line enters the prop at least the actor's half width
## plus the inflation before the sample point (a prop touching or beside an actor never blocks); flat things
## (decals, ground) never block; a prop the actor stands on or against is ignored (unless it says otherwise); a prop must hide several of
## the nine sample points.


## An actor's box: where its feet are, how tall and how wide (half width) it is.
class ActorBox extends RefCounted:
	var feet: Vector3 = Vector3.ZERO
	var height: float = 1.0
	var half_width: float = 0.4

	static func make(p_feet: Vector3, p_height: float, p_half_width: float) -> ActorBox:
		var box := ActorBox.new()
		box.feet = p_feet
		box.height = p_height
		box.half_width = p_half_width
		return box


## A prop's geometry: a local box and the transform that places it in the world. Cache these per room load.
class Candidate extends RefCounted:
	var local_aabb: AABB = AABB()
	var xform: Transform3D = Transform3D.IDENTITY
	## True: something standing right against it can still be hidden by it (a giant pillar).
	var counts_when_touched: bool = false
	## True: a flat drawing that turns to the camera about [member foot] (a giant column). [SeeThroughRule] sets
	## [member xform] for each camera; [member local_aabb] is in the screen's axes about the foot.
	var faces_camera: bool = false
	var foot: Vector3 = Vector3.ZERO

	static func make(p_local_aabb: AABB, p_xform: Transform3D = Transform3D.IDENTITY) -> Candidate:
		var c := Candidate.new()
		c.local_aabb = p_local_aabb
		c.xform = p_xform
		return c

	func world_aabb() -> AABB:
		return xform * local_aabb


## The nine points of [param box] seen from [param camera]: feet / middle / head times centre / left / right
## across the view direction.
static func samples(camera: Vector3, box: ActorBox) -> Array[Vector3]:
	var mid: Vector3 = box.feet + Vector3.UP * (box.height * 0.5)
	var dir: Vector3 = mid - camera
	dir.y = 0.0
	var across: Vector3 = Vector3.UP.cross(dir)
	across = across.normalized() if across.length_squared() > 1e-8 else Vector3.RIGHT
	var points: Array[Vector3] = []
	for y: float in [0.0, 0.5, 1.0]:
		var base: Vector3 = box.feet + Vector3.UP * (box.height * y)
		points.append(base)
		points.append(base - across * box.half_width)
		points.append(base + across * box.half_width)
	return points


## Indices (ascending, no duplicates) of the candidates that hide [param min_samples] sample points of some
## actor from some camera.
static func blockers(cameras: Array[Vector3], actors: Array[ActorBox], candidates: Array[Candidate], inflate: float, min_samples: int, min_height: float = 0.2) -> Array[int]:
	return _run(cameras, actors, candidates, inflate, min_samples, min_height, true)


## Same result as [method blockers] without the broad phase; the reference the tests compare against.
static func blockers_brute(cameras: Array[Vector3], actors: Array[ActorBox], candidates: Array[Candidate], inflate: float, min_samples: int, min_height: float = 0.2) -> Array[int]:
	return _run(cameras, actors, candidates, inflate, min_samples, min_height, false)


static func _run(cameras: Array[Vector3], actors: Array[ActorBox], candidates: Array[Candidate], inflate: float, min_samples: int, min_height: float, broad: bool) -> Array[int]:
	var result: Array[int] = []
	if cameras.is_empty() or actors.is_empty() or candidates.is_empty():
		return result
	var need: int = maxi(min_samples, 1)
	# Actor boxes in the world, and the union hull of everything.
	var actor_aabbs: Array[AABB] = []
	var hull := AABB(cameras[0], Vector3.ZERO)
	for cam: Vector3 in cameras:
		hull = hull.expand(cam)
	for actor: ActorBox in actors:
		var a := AABB(actor.feet - Vector3(actor.half_width, 0.0, actor.half_width), Vector3(actor.half_width * 2.0, actor.height, actor.half_width * 2.0))
		actor_aabbs.append(a)
		hull = hull.merge(a)
	hull = hull.grow(inflate)
	# Per camera and actor, the samples (they do not depend on the candidate).
	var sample_sets: Array = []
	for cam: Vector3 in cameras:
		var per_actor: Array = []
		for actor: ActorBox in actors:
			per_actor.append(samples(cam, actor))
		sample_sets.append(per_actor)
	for index: int in candidates.size():
		var cand: Candidate = candidates[index]
		if cand == null:
			continue
		var world: AABB = cand.world_aabb()
		if world.size.y < min_height:
			continue
		var grown: AABB = world.grow(inflate)
		if broad and not grown.intersects(hull):
			continue
		if not cand.counts_when_touched and _touches_feet(grown, actors):
			continue
		var inv: Transform3D = cand.xform.affine_inverse()
		var local_box: AABB = cand.local_aabb.grow(inflate)
		var hit: bool = false
		for ci: int in cameras.size():
			var cam: Vector3 = cameras[ci]
			for ai: int in actors.size():
				if broad:
					var pair_hull: AABB = actor_aabbs[ai].expand(cam).grow(inflate)
					if not grown.intersects(pair_hull):
						continue
				var actor: ActorBox = actors[ai]
				if _hides(cam, sample_sets[ci][ai], inv, local_box, actor.half_width + inflate, need):
					hit = true
					break
			if hit:
				break
		if hit:
			result.append(index)
	return result


static func _touches_feet(grown: AABB, actors: Array[ActorBox]) -> bool:
	for actor: ActorBox in actors:
		if grown.has_point(actor.feet):
			return true
	return false


## True when the box hides at least [param need] of [param points] from [param cam].
static func _hides(cam: Vector3, points: Array[Vector3], inv: Transform3D, local_box: AABB, margin: float, need: int) -> bool:
	var hidden: int = 0
	var remaining: int = points.size()
	var local_cam: Vector3 = inv * cam
	for p: Vector3 in points:
		remaining -= 1
		var local_p: Vector3 = inv * p
		var t: float = _entry_param(local_cam, local_p, local_box)
		if t >= 0.0:
			var world_len: float = cam.distance_to(p)
			if (1.0 - t) * world_len >= margin:
				hidden += 1
				if hidden >= need:
					return true
		if hidden + remaining < need:
			return false
	return false


## Parameter (0..1) where the segment a to b first enters [param box]; -1 when it does not.
static func _entry_param(a: Vector3, b: Vector3, box: AABB) -> float:
	var t_min: float = 0.0
	var t_max: float = 1.0
	var d: Vector3 = b - a
	var lo: Vector3 = box.position
	var hi: Vector3 = box.end
	for axis: int in 3:
		if absf(d[axis]) < 1e-9:
			if a[axis] < lo[axis] or a[axis] > hi[axis]:
				return -1.0
			continue
		var t1: float = (lo[axis] - a[axis]) / d[axis]
		var t2: float = (hi[axis] - a[axis]) / d[axis]
		if t1 > t2:
			var tmp: float = t1
			t1 = t2
			t2 = tmp
		t_min = maxf(t_min, t1)
		t_max = minf(t_max, t2)
		if t_min > t_max:
			return -1.0
	return t_min
