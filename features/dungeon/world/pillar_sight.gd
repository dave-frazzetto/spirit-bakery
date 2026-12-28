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
## What a running fight must keep in view (empty: exploring).
var _fight_cameras: Array[Vector3] = []
var _fight_targets: Array[FightOcclusion.ActorBox] = []
## The rotation of the fight's cameras.
var _fight_basis: Basis = Basis.IDENTITY


func _init(owner: Node) -> void:
	_fader = FightFader.new(owner)


## Watches the walls and columns of [param walls]; the last room's are dropped.
func watch(walls: InnerWalls, settings: SeeThroughSettings) -> void:
	clear()
	if walls.get_units().is_empty() or settings == null:
		return
	_settings = settings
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
	_meshes = []
	_units = []
	_applied.clear()
	_mesh_of = []
	_candidates = []
	_rule = null
	_wait = 0.0
	end_fight()


## A fight is on: these [param targets] must stay in view from [param cameras] (and from wherever the camera is).
## With cameras it is a depth fight: columns in the way leave completely.
func watch_fight(cameras: Array[Vector3], targets: Array[FightOcclusion.ActorBox],
		basis: Basis = Basis.IDENTITY) -> void:
	_fight_basis = basis
	_fight_cameras = cameras.duplicate()
	_fight_targets = targets.duplicate()
	_wait = 0.0


## Back to what [method tick] is given.
func end_fight() -> void:
	_fight_cameras = []
	_fight_targets = []


## Looks again when it is time. [param exploring_targets] is only called then, and only outside fights: it returns the
## boxes of what must stay in view.
func tick(delta: float, camera: Transform3D, exploring_targets: Callable) -> void:
	if _rule == null:
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = _settings.check_seconds
	var cameras: Array[Vector3] = [camera.origin]
	var bases: Array[Basis] = [camera.basis]
	for at: Vector3 in _fight_cameras:
		cameras.append(at)
		bases.append(_fight_basis)
	var targets: Array[FightOcclusion.ActorBox] = _fight_targets
	if targets.is_empty():
		targets = exploring_targets.call()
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
		# A depth fight (it has cameras): a column between them and the fighters is gone, not half there.
		if front != -INF and _units[index].column \
				and (through.has(index) or _units[index].foot.z > front - _settings.column_fight_margin):
			alpha = 0.0
		if is_equal_approx(alpha, _applied.get(index, 1.0)):
			continue
		if alpha < 1.0:
			_applied[index] = alpha
			_fader.fade_to(_meshes[index], alpha, _settings.fade_out_seconds)
		else:
			_applied.erase(index)
			_fader.restore(_meshes[index], _settings.fade_in_seconds)


func is_faded(node: Node3D) -> bool:
	return _fader.is_faded(node)


## True when [param at] is inside a wall or column, or closer to it than [param margin] metres.
func is_inside_pillar(at: Vector3, margin: float) -> bool:
	return _units.any(func(unit: InnerWalls.Unit) -> bool: return unit.solid.grow(margin).has_point(at))
