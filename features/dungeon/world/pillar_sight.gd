class_name PillarSight
extends RefCounted
## Keeps the drawn low walls and giant columns from hiding what matters: every few frames it asks [SeeThroughRule] which
## stretches and columns ([method InnerWalls.get_units]) are in the way and fades them with a [FightFader] of its own
## (none of them is a prop of the fight's fader). The same check runs
## while exploring and in fights, from what is on screen now, so there is nothing to undo when a fight ends or breaks
## off; [method clear] puts everything back at once when the room goes.

var _fader: FightFader
var _meshes: Array[MeshInstance3D] = []
## The mesh each of [member _candidates] belongs to.
var _mesh_of: PackedInt32Array = []
var _candidates: Array[FightOcclusion.Candidate] = []
var _settings: SeeThroughSettings
var _rule: SeeThroughRule
var _wait: float = 0.0
## What a running fight must keep in view (empty: exploring).
var _fight_cameras: Array[Vector3] = []
var _fight_targets: Array[FightOcclusion.ActorBox] = []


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
			# Something standing right against a giant column is as hidden as anything behind it.
			candidate.counts_when_touched = unit.column
			_candidates.append(candidate)
			_mesh_of.append(_meshes.size())
		_meshes.append(unit.mesh)
	_rule = SeeThroughRule.new(settings, _candidates)


## Brings everything back at once and forgets the room.
func clear() -> void:
	_fader.forget()
	_meshes = []
	_mesh_of = []
	_candidates = []
	_rule = null
	_wait = 0.0
	end_fight()


## A fight is on: these [param targets] must stay in view from [param cameras] (and from wherever the camera is).
func watch_fight(cameras: Array[Vector3], targets: Array[FightOcclusion.ActorBox]) -> void:
	_fight_cameras = cameras.duplicate()
	_fight_targets = targets.duplicate()
	_wait = 0.0


## Back to what [method tick] is given.
func end_fight() -> void:
	_fight_cameras = []
	_fight_targets = []


## Looks again when it is time. [param exploring_targets] is only called then, and only outside fights: it returns the
## boxes of what must stay in view.
func tick(delta: float, camera: Vector3, exploring_targets: Callable) -> void:
	if _rule == null:
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = _settings.check_seconds
	var cameras: Array[Vector3] = [camera]
	cameras.append_array(_fight_cameras)
	var targets: Array[FightOcclusion.ActorBox] = _fight_targets
	if targets.is_empty():
		targets = exploring_targets.call()
	if not _rule.update(_settings.check_seconds, cameras, targets):
		return
	_fader.set_camera_position(camera)
	var through: Dictionary[int, bool] = {}
	for index: int in _rule.see_through():
		through[_mesh_of[index]] = true
	for index: int in _meshes.size():
		if through.has(index):
			_fader.fade_to(_meshes[index], _settings.alpha, _settings.fade_out_seconds)
		else:
			_fader.restore(_meshes[index], _settings.fade_in_seconds)


func is_faded(node: Node3D) -> bool:
	return _fader.is_faded(node)


## True when [param at] is inside a wall or column, or closer to it than [param margin] metres.
func is_inside_pillar(at: Vector3, margin: float) -> bool:
	return _candidates.any(func(c: FightOcclusion.Candidate) -> bool: return c.local_aabb.grow(margin).has_point(at))
