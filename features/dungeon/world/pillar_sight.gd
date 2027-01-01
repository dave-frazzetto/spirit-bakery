class_name PillarSight
extends RefCounted
## Keeps the drawn low walls and giant columns from hiding what matters: every few frames it asks [SeeThroughRule] which
## stretches and columns ([method InnerWalls.get_units]) are in the way and fades them with a [FightFader] of its own
## (none of them is a prop of the fight's fader). The same check runs
## while exploring and in fights, from what is on screen now, so there is nothing to undo when a fight ends or breaks
## off; [method clear] puts everything back at once when the room goes.

var _fader: FightFader
var _meshes: Array[MeshInstance3D] = []
var _units: Array[InnerWalls.Unit] = []
## How faded each mesh that is not solid was last told to be (mesh index -> alpha).
var _applied: Dictionary[int, float] = {}
## The mesh each of [member _candidates] belongs to.
var _mesh_of: PackedInt32Array = []
var _candidates: Array[FightOcclusion.Candidate] = []
var _settings: SeeThroughSettings
var _rule: SeeThroughRule
var _wait: float = 0.0
## What [member _rule] last looked at ([method _view_of]; empty: look again).
var _seen: PackedVector3Array = []
## What a running fight must keep in view (empty: exploring).
var _fight_cameras: Array[Vector3] = []
var _fight_targets: Array[FightOcclusion.ActorBox] = []
## The rotation of the fight's cameras.
var _fight_basis: Basis = Basis.IDENTITY
## The gathering spots that may hide the witch while she explores, and those faded for it.
var _spots: Array[GatheringSpot] = []
var _covering: Array[GatheringSpot] = []
## (Node) -> bool: the fight's own fader still holds that spot (it is coming back after a fight), so it is left alone:
## a fader takes what it finds for the thing as drawn.
var _held_by_fight: Callable


func _init(owner: Node) -> void:
	_fader = FightFader.new(owner)


## Watches the walls and columns of [param walls]; the last room's are dropped.
func watch(walls: InnerWalls, settings: SeeThroughSettings, spots: Array[GatheringSpot] = [],
		held_by_fight: Callable = Callable()) -> void:
	clear()
	if settings == null:
		return
	_settings = settings
	_spots = spots.duplicate()
	_held_by_fight = held_by_fight
	if walls.get_units().is_empty():
		return
	for unit: InnerWalls.Unit in walls.get_units():
		for box: AABB in unit.boxes:
			var candidate := FightOcclusion.Candidate.make(box)
			candidate.faces_camera = unit.column
			candidate.foot = unit.foot
			# Something standing right against a giant column is as hidden as anything behind it.
			candidate.counts_when_touched = unit.column
			_candidates.append(candidate)
			_mesh_of.append(_meshes.size())
		_meshes.append(unit.mesh)
		_units.append(unit)
	_rule = SeeThroughRule.new(settings, _candidates)


## Brings everything back at once and forgets the room.
func clear() -> void:
	_fader.forget()
	_spots = []
	_covering = []
	_meshes = []
	_units = []
	_applied.clear()
	_mesh_of = []
	_candidates = []
	_rule = null
	_wait = 0.0
	end_fight()


## A fight is on: these [param targets] must stay in view from [param cameras] (and from wherever the camera is).
## A column in the way leaves completely, in a depth fight (with cameras) also one near the camera.
func watch_fight(cameras: Array[Vector3], targets: Array[FightOcclusion.ActorBox],
		basis: Basis = Basis.IDENTITY) -> void:
	_fight_basis = basis
	_fight_cameras = cameras.duplicate()
	_fight_targets = targets.duplicate()
	_wait = 0.0
	_seen.clear()


## Back to what [method tick] is given.
func end_fight() -> void:
	# At once, those on their way back too: the fight fades the spots itself, and must find them as drawn.
	for spot: GatheringSpot in _spots:
		if is_instance_valid(spot):
			_fader.restore(spot, 0.0)
	_covering = []
	_fight_cameras = []
	_fight_targets = []
	_seen.clear()


## Looks again when it is time. [param exploring_targets] is only called then, and only outside fights: it returns the
## boxes of what must stay in view.
func tick(delta: float, camera: Transform3D, exploring_targets: Callable) -> void:
	if _settings == null:
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = _settings.check_seconds
	var exploring: Array[FightOcclusion.ActorBox] = []
	if _fight_targets.is_empty():
		exploring = exploring_targets.call()
		# The witch is the first of them.
		_fade_covering_spots(exploring[0])
	if _rule == null:
		return
	var targets: Array[FightOcclusion.ActorBox] = exploring if _fight_targets.is_empty() else _fight_targets
	var view: PackedVector3Array = _view_of(camera, targets)
	if view == _seen and _rule.is_settled():
		return
	_seen = view
	var cameras: Array[Vector3] = [camera.origin]
	var bases: Array[Basis] = [camera.basis]
	for at: Vector3 in _fight_cameras:
		cameras.append(at)
		bases.append(_fight_basis)
	_rule.update(_settings.check_seconds, cameras, targets, bases)
	_fader.set_camera_position(camera.origin)
	var through: Dictionary[int, bool] = {}
	for index: int in _rule.see_through():
		through[_mesh_of[index]] = true
	var front: float = -INF
	if not _fight_cameras.is_empty():
		for target: FightOcclusion.ActorBox in _fight_targets:
			front = maxf(front, target.feet.z)
	for index: int in _meshes.size():
		var alpha: float = _settings.alpha if through.has(index) else 1.0
		# In a fight a column that hides a fighter is gone, not half there; in a depth fight (it has cameras) also one
		# between them and the fighters.
		if _units[index].column and not _fight_targets.is_empty() \
				and (through.has(index) or front != -INF and _units[index].foot.z > front - _settings.column_fight_margin):
			alpha = 0.0
		if _units[index].back != null:
			_units[index].back.visible = alpha >= 1.0
		if is_equal_approx(alpha, _applied.get(index, 1.0)):
			continue
		if alpha < 1.0:
			_applied[index] = alpha
			_fader.fade_to(_meshes[index], alpha, _settings.fade_out_seconds)
		else:
			_applied.erase(index)
			_fader.restore(_meshes[index], _settings.fade_in_seconds)


## Everything that can change between two looks: the camera and the boxes that must stay in view (a fight's own cameras
## only change with [method watch_fight]).
static func _view_of(camera: Transform3D, targets: Array[FightOcclusion.ActorBox]) -> PackedVector3Array:
	var view := PackedVector3Array([camera.origin, camera.basis.x, camera.basis.y, camera.basis.z])
	for target: FightOcclusion.ActorBox in targets:
		view.append(target.feet)
		view.append(Vector3(target.height, target.half_width, 0.0))
	return view


## A spot just in front of the witch, taller than she is, is drawn over her: it turns see-through.
func _fade_covering_spots(witch: FightOcclusion.ActorBox) -> void:
	for spot: GatheringSpot in _spots:
		if not is_instance_valid(spot) or _held_by_fight.is_valid() and _held_by_fight.call(spot):
			continue
		var at: Vector3 = spot.global_position
		var south: float = at.z - witch.feet.z
		var covers: bool = spot.is_visible_in_tree() and south > 0.0 and south < spot.get_visual_height() * _settings.spot_reach \
				and absf(at.x - witch.feet.x) < spot.get_shadow_width() * 0.5
		if covers == _covering.has(spot):
			continue
		if covers:
			_covering.append(spot)
			_fader.fade_to(spot, _settings.spot_alpha, _settings.fade_out_seconds)
		else:
			_covering.erase(spot)
			_fader.restore(spot, _settings.fade_in_seconds)


func is_faded(node: Node3D) -> bool:
	return _fader.is_faded(node)


## True when [param at] is inside a wall or column, or closer to it than [param margin] metres.
func is_inside_pillar(at: Vector3, margin: float) -> bool:
	return _units.any(func(unit: InnerWalls.Unit) -> bool: return unit.solid.grow(margin).has_point(at))
