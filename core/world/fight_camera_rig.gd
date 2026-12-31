class_name FightCameraRig
extends RefCounted
## The fight shots of the world camera (SDD 9), kept apart from [FollowCamera]'s follow path so the shop front and
## the editor previews behave exactly as before. It computes the still home shot (behind the party, looking north)
## from [FightCameraSettings] and moves the camera there through [method FollowCamera.glide_to_pose]. Nothing else
## touches the camera until [method release] or [method reset] hands it back to the follow state.
## The flat row (and a fight where nobody moves) holds the camera too ([method go_flat]): its "home" is the follow lens
## framing the actors, so a spawn or a death re-frames it through the same [method ease_home] as a depth fight.
## Whatever the formation, a re-frame only moves the camera, never an actor; when the group cannot fit even at the
## farthest distance a warning names [member fit_warning_context].

var _camera: FollowCamera
var _settings: FightCameraSettings
var _active: bool = false
## The stored home shot (set by [method go_home], re-framed by [method ease_home], null after release / reset).
var _home: FightCameraPose
var _kick_tween: Tween
var _ease_tween: Tween
var _pushed: bool = false
## True from the victory ease until the camera is released: [method ease_home] does nothing, so nothing snaps it back.
var _victory_held: bool = false
## True while the held shot is the flat row's (follow lens, see [method go_flat]).
var _flat: bool = false
## Which fight is framed (room and encounter), named by the warning when the group cannot fit.
var fit_warning_context: String = ""

## Emitted when the home ease finished or was cleared (a waiter wakes).
signal eased_home


func _init(camera: FollowCamera, settings: FightCameraSettings = null) -> void:
	_camera = camera
	_settings = settings


func get_settings() -> FightCameraSettings:
	if _settings == null:
		_settings = FightCameraSettings.load_default()
	return _settings


## True from [method go_home] until [method release] or [method reset].
func is_active() -> bool:
	return _active


## The home shot framing [param points] (actor feet and heads). The camera looks exactly north with the home tilt;
## it is moved sideways by up to [member FightCameraSettings.side_offset] towards the enemy side (+x, or -x when
## [param mirrored]) so the witch hides the enemies less. The sideways move pushes the group away from the middle
## of the frame (near points more than far ones), so it is cut short, by bisection on the real projection, as soon as
## a point would leave the settings' frame_rect.
func home_pose(points: Array[Vector3], mirrored: bool) -> FightCameraPose:
	var s: FightCameraSettings = get_settings()
	var pose := FightCameraPose.new()
	pose.rotation = s.home_rotation()
	pose.fov = s.home_fov
	if points.is_empty() or _camera == null:
		pose.position = _camera.global_position if _camera != null else Vector3.ZERO
		return pose
	var dx: float = -s.side_offset if mirrored else s.side_offset
	var rect: Rect2 = _camera.get_settings().frame_rect
	var fit: Dictionary = _camera.framing_pose(points, pose.rotation, pose.fov, s.min_distance, s.max_distance, rect)
	var base: Vector3 = fit.position
	var best := 0.0
	if not is_zero_approx(dx) and fit.fits:
		var lo := 0.0
		var hi := 1.0
		if _fits_horizontally(points, base + Vector3(dx, 0.0, 0.0), pose, rect):
			best = 1.0
		else:
			for i: int in 14:
				var mid: float = (lo + hi) * 0.5
				if _fits_horizontally(points, base + Vector3(dx * mid, 0.0, 0.0), pose, rect):
					lo = mid
				else:
					hi = mid
			best = lo
	pose.position = base + Vector3(dx * best, 0.0, 0.0)
	pose.distance = fit.distance
	pose.fits = fit.fits
	return pose


## True when every point of [param points] is inside [param rect] horizontally with the camera at [param at].
func _fits_horizontally(points: Array[Vector3], at: Vector3, pose: FightCameraPose, rect: Rect2) -> bool:
	var width: float = _camera.get_viewport().get_visible_rect().size.x if _camera.is_inside_tree() else 1920.0
	for p: Vector3 in points:
		var x: float = _camera.screen_point_from(at, p, pose.rotation, pose.fov).x
		if not is_finite(x):
			return false
		var f: float = x / width
		if f < rect.position.x - 0.0001 or f > rect.end.x + 0.0001:
			return false
	return true


## The flat row's shot framing [param points]: the follow lens (tilt and field of view of [CameraSettings]), as close
## as the points fit [member CameraSettings.frame_rect], up to the larger of
## [member CameraSettings.frame_max_distance] and [member FightCameraSettings.max_distance].
func flat_pose(points: Array[Vector3]) -> FightCameraPose:
	var pose := FightCameraPose.new()
	var cs: CameraSettings = _camera.get_settings()
	pose.rotation = cs.view_rotation()
	pose.fov = cs.fov
	if points.is_empty():
		pose.position = _camera.global_position
		return pose
	var fit: Dictionary = _camera.framing_pose(points, pose.rotation, pose.fov, cs.frame_min_distance,
			maxf(cs.frame_max_distance, get_settings().max_distance), cs.frame_rect)
	pose.position = fit.position
	pose.distance = fit.distance
	pose.fits = fit.fits
	return pose


## The shot the held formation frames [param points] with: [method flat_pose] in the flat row, else
## [method home_pose].
func frame_pose(points: Array[Vector3], mirrored: bool) -> FightCameraPose:
	return flat_pose(points) if _flat else home_pose(points, mirrored)


## True while the held shot is the flat row's.
func is_flat() -> bool:
	return _flat


## Glides the camera to the home shot (awaitable; [param seconds] <= 0 is immediate) and takes it over.
func go_home(points: Array[Vector3], mirrored: bool, seconds: float) -> void:
	_flat = false
	await _take(home_pose(points, mirrored), seconds)


## Glides the camera to the flat row's shot of [param points] ([method flat_pose]) and takes it over: the flat row
## and a fight where nobody moves. Awaitable; [param seconds] <= 0 is immediate.
func go_flat(points: Array[Vector3], seconds: float) -> void:
	_flat = true
	await _take(flat_pose(points), seconds)


func _take(pose: FightCameraPose, seconds: float) -> void:
	_kill_ease()
	_active = true
	_home = pose
	_pushed = false
	_victory_held = false
	_warn_if_unfit(pose)
	await _camera.glide_to_pose(pose.position, pose.rotation, pose.fov, seconds)


## The safety net of the pull-back: a group that does not fit even at the farthest distance is a layout to fix.
func _warn_if_unfit(pose: FightCameraPose) -> void:
	if pose != null and not pose.fits:
		push_warning("Fight camera: the group does not fit at the farthest distance (%.1f m)%s" % [pose.distance,
				(": " + fit_warning_context) if not fit_warning_context.is_empty() else ""])


## Where [param point] is drawn (viewport pixels) with the camera at [param pose]; [constant Vector2.INF] behind it.
func screen_point(pose: FightCameraPose, point: Vector3) -> Vector2:
	return _camera.screen_point_from(pose.position, point, pose.rotation, pose.fov)


## Glides the camera back to the follow state (awaitable) and gives it up.
func release(seconds: float) -> void:
	clear_kick()
	_kill_ease()
	_active = false
	_flat = false
	_home = null
	_victory_held = false
	await _camera.release(seconds)


## Back to the follow view at once (every abnormal exit of a fight). Safe to call at any time.
func reset() -> void:
	clear_kick()
	_kill_ease()
	_active = false
	_flat = false
	_home = null
	_pushed = false
	_victory_held = false
	_camera.snap()
	eased_home.emit()


## The stored home shot, or null.
func get_home() -> FightCameraPose:
	return _home


## True when the camera is exactly at the stored home shot: active, no kick, no push or ease running.
func is_at_home() -> bool:
	if not _active or _home == null:
		return false
	if _camera.h_offset != 0.0 or _camera.v_offset != 0.0 or _pushed:
		return false
	if _ease_tween != null and _ease_tween.is_valid() and _ease_tween.is_running():
		return false
	return _camera.global_position.is_equal_approx(_home.position) and _camera.rotation.is_equal_approx(_home.rotation) \
			and is_equal_approx(_camera.fov, _home.fov)


## The home-ease tween while it runs, else null.
func ease_tween() -> Tween:
	if _ease_tween != null and _ease_tween.is_valid() and _ease_tween.is_running():
		return _ease_tween
	return null


## Pushes the camera in from the stored home shot towards [param point] (an enemy's chest): [param strength] 0..1
## of [member FightCameraSettings.push_in_fraction] along the home-camera-to-point ray, turned a few degrees
## towards it. The advance is halved until every [param keep_in_frame] point (the witch's and Obi's feet and
## heads) stays inside the viewport shrunk by [member FightCameraSettings.push_in_edge_margin]. Never awaited: a
## new push replaces the running one. Does nothing without a stored home. [param seconds] <= 0 sets it at once.
func push_in(point: Vector3, strength: float, seconds: float, keep_in_frame: Array[Vector3]) -> void:
	if not _active or _home == null or strength <= 0.0:
		return
	var s: FightCameraSettings = get_settings()
	var to_point: Vector3 = point - _home.position
	var width_half: float = 960.0
	if _camera.is_inside_tree():
		width_half = _camera.get_viewport().get_visible_rect().size.x * 0.5
	var home_x: float = screen_point(_home, point).x
	var dx: float = clampf((home_x - width_half) / width_half, -1.0, 1.0) if is_finite(home_x) else 0.0
	var yaw: float = -dx * deg_to_rad(s.push_in_turn_degrees) * strength
	var rot: Vector3 = _home.rotation + Vector3(0.0, yaw, 0.0)
	var advance: float = s.push_in_fraction * strength
	var target := FightCameraPose.new()
	target.rotation = rot
	target.fov = _home.fov
	target.position = _home.position + to_point * advance
	for i: int in 6:
		if _keeps_in_frame(target, keep_in_frame, s.push_in_edge_margin):
			break
		advance *= 0.5
		target.position = _home.position + to_point * advance
	if not _keeps_in_frame(target, keep_in_frame, s.push_in_edge_margin):
		target.position = _home.position
		target.rotation = _home.rotation
	_kill_ease()
	_pushed = true
	_camera.glide_to_pose(target.position, target.rotation, target.fov, seconds)


## The victory ease (SDD 9, Camera: Victory): moves the camera [param fraction] of the way from the home shot to
## [param point] (the party's chest), keeping the same look direction. The advance is halved until every
## [param keep_in_frame] point stays in the viewport and, when valid, [param position_ok] (Callable(Vector3) -> bool,
## false when the camera would end inside a solid prop) accepts the place. It replaces any running ease or push, never
## awaits, and leaves the camera off the home shot (so [method is_at_home] is false) until [method release].
## [param seconds] <= 0 sets it at once. Does nothing without a stored home.
func ease_toward(point: Vector3, fraction: float, seconds: float, keep_in_frame: Array[Vector3],
		position_ok: Callable = Callable()) -> void:
	if not _active or _home == null or fraction <= 0.0:
		return
	var s: FightCameraSettings = get_settings()
	var target := FightCameraPose.new()
	target.rotation = _home.rotation
	target.fov = _home.fov
	var to_point: Vector3 = point - _home.position
	var advance: float = fraction
	var ok: bool = false
	for i: int in 6:
		target.position = _home.position + to_point * advance
		ok = _keeps_in_frame(target, keep_in_frame, s.push_in_edge_margin) \
				and (not position_ok.is_valid() or bool(position_ok.call(target.position)))
		if ok:
			break
		advance *= 0.5
	if not ok:
		return
	_kill_ease()
	_pushed = true
	_victory_held = true
	_camera.glide_to_pose(target.position, target.rotation, target.fov, seconds)


func _keeps_in_frame(pose: FightCameraPose, points: Array[Vector3], margin: float) -> bool:
	if points.is_empty():
		return true
	var size := Vector2(1920.0, 1080.0)
	if _camera.is_inside_tree():
		size = _camera.get_viewport().get_visible_rect().size
	for p: Vector3 in points:
		var at: Vector2 = screen_point(pose, p)
		if not is_finite(at.x) or not is_finite(at.y):
			return false
		if at.x < size.x * margin or at.x > size.x * (1.0 - margin) or at.y < size.y * margin or at.y > size.y * (1.0 - margin):
			return false
	return true


## Eases the camera back to the stored home shot over [param seconds] (never awaited here; [signal eased_home]
## fires at the end) and returns the tween (null when it is already there or snapped). A non-empty
## [param new_points] re-frames the home shot first ([method frame_pose]: an enemy spawned or died; the camera pulls
## back or comes in, nobody moves). [param seconds] <= 0 snaps.
func ease_home(seconds: float, new_points: Array[Vector3] = [], mirrored: bool = false) -> Tween:
	if not _active or _home == null or _victory_held:
		return null
	_kill_ease()
	if not new_points.is_empty():
		_home = frame_pose(new_points, mirrored)
		_warn_if_unfit(_home)
	_pushed = false
	var moves: bool = not (_camera.global_position.is_equal_approx(_home.position) and _camera.rotation.is_equal_approx(_home.rotation) \
			and is_equal_approx(_camera.fov, _home.fov))
	if seconds <= 0.0 or not _camera.is_inside_tree() or not moves:
		_camera.glide_to_pose(_home.position, _home.rotation, _home.fov, 0.0)
		eased_home.emit()
		return null
	_camera.hold()
	var tween: Tween = _camera.create_tween()
	_ease_tween = tween
	tween.set_parallel()
	tween.tween_property(_camera, ^"global_position", _home.position, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_camera, ^"rotation", _home.rotation, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_camera, ^"fov", _home.fov, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.finished.connect(_on_ease_finished.bind(tween))
	return tween


func _on_ease_finished(tween: Tween) -> void:
	if tween == _ease_tween:
		_ease_tween = null
		eased_home.emit()


func _kill_ease() -> void:
	if _ease_tween != null and _ease_tween.is_valid():
		_ease_tween.kill()
	_ease_tween = null


## A short damped shake of the camera (additive h_offset / v_offset, not a second camera) of [param size] camera
## units over [param seconds], to and fro [param cycles] times (0: as often as the settings say). Works with or without the home shot (the flat row kicks too). Ends at exactly 0.
## A live screen read must use unproject_position: the pose-based [method screen_point] ignores the offsets.
func kick(size: float, seconds: float, cycles: float = 0.0) -> void:
	_kill_kick()
	if size <= 0.0 or seconds <= 0.0 or not _camera.is_inside_tree():
		return
	var times: float = cycles if cycles > 0.0 else get_settings().kick_shake_cycles
	_kick_tween = _camera.create_tween()
	_kick_tween.tween_method(_apply_kick.bind(size, times), 1.0, 0.0, seconds)
	_kick_tween.finished.connect(_on_kick_finished)


func _apply_kick(f: float, size: float, cycles: float) -> void:
	var phase: float = (1.0 - f) * cycles * TAU
	_camera.v_offset = -size * f * cos(phase)
	_camera.h_offset = size * 0.35 * f * sin(phase)


func _on_kick_finished() -> void:
	_kick_tween = null
	_camera.h_offset = 0.0
	_camera.v_offset = 0.0


func _kill_kick() -> void:
	if _kick_tween != null and _kick_tween.is_valid():
		_kick_tween.kill()
	_kick_tween = null


## Stops a kick and zeroes the offsets.
func clear_kick() -> void:
	_kill_kick()
	_camera.h_offset = 0.0
	_camera.v_offset = 0.0
	eased_home.emit()
