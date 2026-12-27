class_name PillarSight
extends RefCounted
## Keeps giant pillars from hiding what matters: every few frames it asks [SeeThroughRule] which shafts are in the way
## and fades them with a [FightFader] of its own (a shaft is never a prop of the fight's fader). The same check runs
## while exploring and in fights, from what is on screen now, so there is nothing to undo when a fight ends or breaks
## off; [method clear] puts everything back at once when the room goes.

var _fader: FightFader
var _shafts: Array[MeshInstance3D] = []
var _candidates: Array[FightOcclusion.Candidate] = []
var _settings: SeeThroughSettings
var _rule: SeeThroughRule
var _wait: float = 0.0
## What a running fight must keep in view (empty: exploring).
var _fight_cameras: Array[Vector3] = []
var _fight_targets: Array[FightOcclusion.ActorBox] = []


func _init(owner: Node) -> void:
	_fader = FightFader.new(owner)


## Watches the pillars of [param walls]; the last room's are dropped.
func watch(walls: InnerWalls, settings: SeeThroughSettings) -> void:
	clear()
	_shafts = walls.get_shafts().duplicate()
	if _shafts.is_empty() or settings == null:
		return
	_settings = settings
	for box: AABB in walls.get_shaft_boxes():
		var candidate := FightOcclusion.Candidate.make(box)
		# Something standing right against a giant pillar is as hidden as anything behind it.
		candidate.counts_when_touched = true
		_candidates.append(candidate)
	_rule = SeeThroughRule.new(settings, _candidates)


## Brings every pillar back at once and forgets the room.
func clear() -> void:
	_fader.forget()
	_shafts = []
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
	var through: Array[int] = _rule.see_through()
	for index: int in _shafts.size():
		var shaft: MeshInstance3D = _shafts[index]
		if through.has(index):
			_fader.fade_to(shaft, _settings.alpha, _settings.fade_out_seconds)
		else:
			_fader.restore(shaft, _settings.fade_in_seconds)


func is_faded(node: Node3D) -> bool:
	return _fader.is_faded(node)


## True when [param at] is inside a pillar or closer to it than [param margin] metres.
func is_inside_pillar(at: Vector3, margin: float) -> bool:
	return _candidates.any(func(c: FightOcclusion.Candidate) -> bool: return c.local_aabb.grow(margin).has_point(at))
