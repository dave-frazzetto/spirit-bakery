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


## Looks again, [param seconds] after the last time. Returns true when some pillar changed.
func update(seconds: float, cameras: Array[Vector3], targets: Array[FightOcclusion.ActorBox]) -> bool:
	var before: Array[int] = see_through()
	for index: int in before:
		_left[index] -= seconds
	for index: int in FightOcclusion.blockers(cameras, targets, _pillars, _settings.inflate, _settings.min_samples):
		_left[index] = _settings.hold_seconds
	for index: int in _pillars.size():
		if cameras.any(_is_close.bind(_pillars[index])):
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


## A thing in the room matters only while the witch is near it.
static func is_near(witch: Vector3, thing: Vector3, metres: float) -> bool:
	return Vector2(thing.x - witch.x, thing.z - witch.z).length() <= metres


## True when the camera stands so close to the pillar that it would fill the view.
func _is_close(camera: Vector3, pillar: FightOcclusion.Candidate) -> bool:
	return pillar.world_aabb().grow(_settings.camera_clearance).has_point(camera)
