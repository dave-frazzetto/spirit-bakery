class_name SeeThroughRule
extends RefCounted
## Which giant pillars are see-through right now. Node-free: [method update] gets what the cameras must see
## ([FightOcclusion] boxes) and the pillars' boxes. A pillar turns see-through as soon as it hides something and comes
## back only after it has hidden nothing for a moment, so it never flickers at the edge of the view.

var _settings: SeeThroughSettings
var _pillars: Array[FightOcclusion.Candidate] = []
## Seconds each see-through pillar still stays so (pillar index -> seconds).
var _left: Dictionary[int, float] = {}


func _init(settings: SeeThroughSettings, pillars: Array[FightOcclusion.Candidate]) -> void:
	_settings = settings
	_pillars = pillars


## Looks again, [param seconds] after the last time. [param bases] are the cameras' rotations, in the order of
## [param cameras] (needed only for pillars that turn to the camera; missing ones count as level). Returns true when some
## pillar changed.
func update(seconds: float, cameras: Array[Vector3], targets: Array[FightOcclusion.ActorBox],
		bases: Array[Basis] = []) -> bool:
	var before: Array[int] = see_through()
	for index: int in before:
		_left[index] -= seconds
	for i: int in cameras.size():
		var basis: Basis = bases[i] if i < bases.size() else Basis.IDENTITY
		for pillar: FightOcclusion.Candidate in _pillars:
			if pillar.faces_camera:
				pillar.xform = Transform3D(basis, pillar.foot)
		var one: Array[Vector3] = [cameras[i]]
		for index: int in FightOcclusion.blockers(one, targets, _pillars, _settings.inflate, _settings.min_samples):
			_left[index] = _settings.hold_seconds
		for index: int in _pillars.size():
			if _is_close(cameras[i], basis, _pillars[index]):
				_left[index] = _settings.hold_seconds
	for index: int in before:
		if _left[index] <= 0.0:
			_left.erase(index)
	return see_through() != before


## Indices of the see-through pillars, ascending.
func see_through() -> Array[int]:
	var list: Array[int] = _left.keys()
	list.sort()
	return list


## True when looking again at the same things would change nothing: no see-through pillar is waiting to come back.
func is_settled() -> bool:
	for index: int in _left:
		if _left[index] < _settings.hold_seconds:
			return false
	return true


## A thing in the room matters only while the witch is near it.
static func is_near(witch: Vector3, thing: Vector3, metres: float) -> bool:
	return Vector2(thing.x - witch.x, thing.z - witch.z).length() <= metres


## True when the camera stands so close to the pillar that it would fill the view.
func _is_close(camera: Vector3, basis: Basis, pillar: FightOcclusion.Candidate) -> bool:
	if not pillar.faces_camera:
		return pillar.world_aabb().grow(_settings.camera_clearance).has_point(camera)
	# A drawing turned to the camera lies wholly at its foot's depth: close when that is little and it is in the view.
	var away: Vector3 = pillar.foot - camera
	var depth: float = away.dot(-basis.z)
	var beside: float = absf(away.dot(basis.x)) - pillar.local_aabb.size.x * 0.5
	return depth > 0.0 and depth < _settings.column_near_depth and beside < depth * _settings.column_near_spread
