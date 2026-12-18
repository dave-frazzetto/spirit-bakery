class_name FightCameraRig
extends RefCounted
## The fight shots of the world camera (SDD 9), kept apart from [FollowCamera]'s follow path so the shop front and
## the editor previews behave exactly as before. It computes the still home shot (behind the party, looking north)
## from [FightCameraSettings] and moves the camera there through [method FollowCamera.glide_to_pose]. Nothing else
## touches the camera until [method release] or [method reset] hands it back to the follow state.

var _camera: FollowCamera
var _settings: FightCameraSettings
var _active: bool = false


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


## Glides the camera to the home shot (awaitable; [param seconds] <= 0 is immediate) and takes it over.
func go_home(points: Array[Vector3], mirrored: bool, seconds: float) -> void:
	var pose: FightCameraPose = home_pose(points, mirrored)
	_active = true
	await _camera.glide_to_pose(pose.position, pose.rotation, pose.fov, seconds)


## Where [param point] is drawn (viewport pixels) with the camera at [param pose]; [constant Vector2.INF] behind it.
func screen_point(pose: FightCameraPose, point: Vector3) -> Vector2:
	return _camera.screen_point_from(pose.position, point, pose.rotation, pose.fov)


## Glides the camera back to the follow state (awaitable) and gives it up.
func release(seconds: float) -> void:
	_active = false
	await _camera.release(seconds)


## Back to the follow view at once (every abnormal exit of a fight). Safe to call at any time.
func reset() -> void:
	_active = false
	_camera.snap()
