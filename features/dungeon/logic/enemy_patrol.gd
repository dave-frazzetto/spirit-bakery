class_name EnemyPatrol
extends RefCounted
## The movement rules of one enemy group in a room (node-free; [WorldEnemy] applies them against the real walls):
## idle, a short walk to a spot near home, chase when the witch is close and seen, give up and walk home. Ground plane
## only (x, z as Vector2). The numbers are a [PatrolSettings].

enum Mode { IDLE, WALK, CHASE, RETURN }

const ARRIVED := 0.15
## Blocked this long (seconds) and a walk is over.
const BLOCKED_LIMIT := 0.5
## A chase starts only this fraction of the leash away from home.
const LEASH_START := 0.8
## A chasing enemy stops this far from the witch's centre (metres): the fight trigger fires first anyway.
const STOP_SHORT := 0.7
## Spacing (metres) of the points a post enemy remembers of its way out.
const CRUMB := 0.15

var mode: Mode = Mode.IDLE
var home: Vector2 = Vector2.ZERO
var pos: Vector2 = Vector2.ZERO
## False: the enemy stays at its post (a guard) and only chases.
var roams: bool = true
## How far it notices the witch.
var aggro: float = 6.0
## Distance walked on the last step, in metres (the picture bobs while it is above 0).
var moved: float = 0.0

var _settings: PatrolSettings
var _rng := RandomNumberGenerator.new()
var _target: Vector2 = Vector2.ZERO
var _timer: float = 0.0
var _blocked: float = 0.0
var _lost: float = 0.0
## A post enemy's way out from home, oldest first: every point was free when it stood there.
var _trail := PackedVector2Array()
var _retracing: bool = false


func _init(settings: PatrolSettings, home_at: Vector2, roaming: bool, aggro_radius: float, seed_value: int) -> void:
	_settings = settings
	home = home_at
	pos = home_at
	roams = roaming
	aggro = aggro_radius
	_rng.seed = seed_value
	# Enemies of a room do not all start walking on the same frame.
	_timer = _rng.randf_range(0.0, maxf(settings.idle_max_seconds, 0.01))


## One step of [param delta] seconds; returns where the enemy stands now. [param witch]: her position; [param sees]:
## a clear line to her; [param can_chase]: false in grace, fights and overlays (a chase ends then);
## [param is_free]: Callable(Vector2) -> bool, whether the enemy may stand there.
func step(delta: float, witch: Vector2, sees: bool, can_chase: bool, is_free: Callable) -> Vector2:
	moved = 0.0
	var to_witch: float = pos.distance_to(witch)
	var before: Mode = mode
	if mode == Mode.CHASE:
		_lost = 0.0 if sees else _lost + delta
		if not can_chase or to_witch > aggro * _settings.release_factor or pos.distance_to(home) > _settings.leash \
				or _lost > _settings.lose_sight_seconds:
			mode = Mode.RETURN
	elif (mode == Mode.IDLE or mode == Mode.WALK) and can_chase and sees and to_witch <= aggro \
			and witch.distance_to(home) <= _settings.leash and pos.distance_to(home) <= _settings.leash * LEASH_START:
		# Only from rest, and well inside the leash: no flip-flop at its edge.
		mode = Mode.CHASE
		_lost = 0.0
	if mode != before:
		_blocked = 0.0
	match mode:
		Mode.CHASE:
			# It stops a body's width short: it never walks into her.
			if to_witch > STOP_SHORT:
				_move_toward(witch, _settings.chase_speed, delta, is_free)
		Mode.RETURN:
			_move_toward(_way_home(), _settings.return_speed, delta, is_free)
			# A roamer may rest where it is blocked. A post enemy must reach its door: it goes back the way it came.
			if pos.distance_to(home) <= ARRIVED or (roams and _blocked > BLOCKED_LIMIT):
				_rest()
			elif _blocked > BLOCKED_LIMIT:
				_retracing = true
				_blocked = 0.0
		Mode.WALK:
			_move_toward(_target, _settings.walk_speed, delta, is_free)
			if pos.distance_to(_target) <= ARRIVED or _blocked > BLOCKED_LIMIT:
				_rest()
		_:
			_timer -= delta
			if _timer <= 0.0 and roams and _settings.roam_radius > 0.0:
				_pick_target(is_free)
	if not roams and mode != Mode.IDLE and not _retracing:
		_remember()
	return pos


func is_chasing() -> bool:
	return mode == Mode.CHASE


func _rest() -> void:
	mode = Mode.IDLE
	_blocked = 0.0
	_trail.clear()
	_retracing = false
	_timer = _rng.randf_range(_settings.idle_min_seconds, maxf(_settings.idle_min_seconds, _settings.idle_max_seconds))


## Adds where it stands to the trail; back at an earlier point, the loop walked since then is forgotten.
func _remember() -> void:
	for i: int in _trail.size():
		if pos.distance_to(_trail[i]) < CRUMB:
			_trail.resize(i + 1)
			return
	_trail.append(pos)


## Where to head on the way home: straight there, or the last point of the trail while retracing it.
func _way_home() -> Vector2:
	if not _retracing:
		return home
	while not _trail.is_empty() and pos.distance_to(_trail[-1]) < 0.01:
		_trail.remove_at(_trail.size() - 1)
	return home if _trail.is_empty() else _trail[-1]


func _pick_target(is_free: Callable) -> void:
	for attempt: int in 6:
		var angle: float = _rng.randf() * TAU
		var reach: float = _settings.roam_radius * sqrt(_rng.randf())
		var candidate: Vector2 = home + Vector2.from_angle(angle) * reach
		if is_free.call(candidate):
			_target = candidate
			mode = Mode.WALK
			_blocked = 0.0
			return
	_rest()


func _move_toward(goal: Vector2, speed: float, delta: float, is_free: Callable) -> void:
	var offset: Vector2 = goal - pos
	if offset.length() < 0.001:
		return
	var step: Vector2 = offset.normalized() * minf(speed * delta, offset.length())
	var next: Vector2 = pos + step
	if not is_free.call(next):
		# Slide along a wall: try one axis at a time.
		var along_x: Vector2 = pos + Vector2(step.x, 0.0)
		var along_z: Vector2 = pos + Vector2(0.0, step.y)
		if absf(step.x) >= absf(step.y) and is_free.call(along_x):
			next = along_x
		elif is_free.call(along_z):
			next = along_z
		elif is_free.call(along_x):
			next = along_x
		else:
			_blocked += delta
			return
	moved = pos.distance_to(next)
	_blocked = _blocked + delta if moved < step.length() * 0.2 else 0.0
	pos = next
