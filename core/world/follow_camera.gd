@tool
class_name FollowCamera
extends Camera3D
## The world camera (SDD 5, 7): perspective, fixed tilt, no yaw. It follows
## [member target] smoothly while exploring, glides to frame a fight in the
## upper part of the screen (above the card UI) and eases back afterwards.
## Its lens, tilt, distance and framing come from [CameraSettings] (`data/world/camera_settings.tres`, shared by
## the whole game). In the editor it previews the game view over [member editor_focus]: select it and tick
## "Preview" in the 3D viewport, then edit the settings file and watch the view change.

## The settings to use. Empty = the shared `data/world/camera_settings.tres` (leave it empty unless testing).
@export var settings: CameraSettings
## This scene's own extra follow distance on top of the shared one, in metres (the shop front stands further back).
@export var extra_distance: float = 0.0
## This scene's own move of the followed point on top of the shared [member CameraSettings.focus_offset].
@export var focus_shift: Vector3 = Vector3.ZERO
## How far left and right of the room's middle (x = 0) the camera may follow, in metres: keeps a small room filling the
## screen when the witch stands by a side wall. 0 = no limit.
@export_range(0.0, 50.0, 0.1) var follow_limit_x: float = 0.0

## The dungeon's exploring camera: uses the "Exploring the dungeon" settings (its own distance, closer in touch mode, and
## a look ahead when the witch walks up or down the screen). [member extra_distance] and [member focus_shift] still add.
@export var exploring: bool = false

@export_group("Editor preview")
## In the editor the camera sits where it would be with the witch standing on this node (on the floor).
@export var editor_focus: Node3D
## A preview-only camera (room layouts): it removes itself when the game runs.
@export var editor_only: bool = false

var target: Node3D
## Gives the exploring camera more distance for the followed point it gets (Vector3 -> metres); invalid = none.
var pull_back: Callable

var _following: bool = true
var _tween: Tween
var _settings: CameraSettings
## Metres the exploring camera aims ahead of the witch along the screen's up and down (positive = down).
var _ahead: float = 0.0


func _ready() -> void:
	if editor_only and not Engine.is_editor_hint():
		current = false
		queue_free()
		return
	_apply_lens()


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		_preview_in_editor()
		return
	if not _following or target == null:
		return
	_update_look_ahead(delta)
	var wanted: Vector3 = _follow_position()
	global_position = global_position.lerp(wanted, 1.0 - exp(-get_settings().follow_speed * delta))


## The settings in use: [member settings], or the shared file.
func get_settings() -> CameraSettings:
	if settings != null:
		return settings
	if _settings == null:
		_settings = CameraSettings.load_default()
	return _settings


func is_following() -> bool:
	return _following


## Jumps to the follow view at once (room entry, teleports).
func snap() -> void:
	_kill_tween()
	h_offset = 0.0
	v_offset = 0.0
	_ahead = 0.0
	_following = true
	_apply_lens()
	if target != null:
		global_position = _follow_position()


## Stops following and stays where it is (until [method snap], [method frame_points] or [method release]).
func hold() -> void:
	_kill_tween()
	_ahead = 0.0
	_following = false


## Glides so every point in [param points] (actor feet and heads) fits [member CameraSettings.frame_rect], centred and as
## close as it fits. Awaitable; [param seconds] <= 0 jumps.
func frame_points(points: Array[Vector3], seconds: float) -> void:
	_following = false
	var to: Vector3 = framing_position(points)
	await _glide(to, seconds)


## Eases back to the follow view (position, rotation and field of view), then follows again. Awaitable. Without a
## target the lens is still restored.
func release(seconds: float) -> void:
	if target != null:
		await glide_to_pose(_follow_position(), get_settings().view_rotation(), get_settings().fov, seconds)
	else:
		_kill_tween()
		_apply_lens()
	_following = true


## Glides the camera to a whole pose: position, rotation (Euler, small angles) and field of view together. Stops
## following. Awaitable; [param seconds] <= 0 or outside the tree sets it at once.
func glide_to_pose(pos: Vector3, rot: Vector3, fov_deg: float, seconds: float) -> void:
	_following = false
	_ahead = 0.0
	_kill_tween()
	if seconds <= 0.0 or not is_inside_tree():
		global_position = pos
		rotation = rot
		fov = fov_deg
		return
	var moves: bool = not global_position.is_equal_approx(pos)
	var turns: bool = not rotation.is_equal_approx(rot)
	var zooms: bool = not is_equal_approx(fov, fov_deg)
	if not (moves or turns or zooms):
		return
	var tween: Tween = create_tween()
	_tween = tween
	tween.set_parallel()
	if moves:
		tween.tween_property(self, ^"global_position", pos, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if turns:
		tween.tween_property(self, ^"rotation", rot, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if zooms:
		tween.tween_property(self, ^"fov", fov_deg, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tween.finished


## True when the lens (rotation and field of view) is the follow state.
func lens_is_follow() -> bool:
	var s: CameraSettings = get_settings()
	return rotation.is_equal_approx(s.view_rotation()) and is_equal_approx(fov, s.fov)


## The camera's current pose: {position, rotation, fov}.
func get_pose() -> Dictionary:
	return {"position": global_position, "rotation": rotation, "fov": fov}


## Camera position (same rotation as always) that fits [param points] in [member CameraSettings.frame_rect]: the
## smallest distance in [CameraSettings.frame_min_distance, CameraSettings.frame_max_distance] whose framing fits, with the points'
## screen bounds centred in the rect.
func framing_position(points: Array[Vector3]) -> Vector3:
	if points.is_empty():
		return global_position
	var s: CameraSettings = get_settings()
	return fit_pose(points, s.view_rotation(), fov, _aspect(), s.frame_rect, s.frame_min_distance, s.frame_max_distance).position


## [method framing_position] for any view: [param rotation] and [param fov_deg] are the lens to frame with and
## [param min_d] / [param max_d] the distance range. Uses this camera's aspect and the settings' frame_rect.
## Returns {position, distance, fits}.
## [param rect] replaces the settings' frame_rect when it has a size.
func framing_pose(points: Array[Vector3], rotation_euler: Vector3, fov_deg: float, min_d: float, max_d: float,
		rect: Rect2 = Rect2()) -> Dictionary:
	if points.is_empty():
		return {"position": global_position, "distance": min_d, "fits": false}
	var frame: Rect2 = rect if rect.has_area() else get_settings().frame_rect
	return fit_pose(points, rotation_euler, fov_deg, _aspect(), frame, min_d, max_d)


## Width over height of the view (the viewport's, or 16:9 outside the tree).
func view_aspect() -> float:
	return _aspect()


## Pure framing maths: the smallest distance in [param min_d, param max_d] at which [param points] fit
## [param frame_rect] (screen fractions) when looking with [param rotation_euler] and [param fov_deg] on a screen
## of [param aspect], the points' screen bounds centred in the rect. Returns {position, distance, fits}; when
## nothing fits, the farthest distance and fits = false.
static func fit_pose(points: Array[Vector3], rotation_euler: Vector3, fov_deg: float, aspect: float, frame_rect: Rect2,
		min_d: float, max_d: float) -> Dictionary:
	var lo: float = min_d
	var hi: float = maxf(max_d, lo)
	var at_lo: Dictionary = _fit_at(points, lo, rotation_euler, fov_deg, aspect, frame_rect)
	if at_lo.fits:
		return {"position": at_lo.position, "distance": lo, "fits": true}
	for i: int in 24:
		var mid: float = (lo + hi) * 0.5
		if _fit_at(points, mid, rotation_euler, fov_deg, aspect, frame_rect).fits:
			hi = mid
		else:
			lo = mid
	var at_hi: Dictionary = _fit_at(points, hi, rotation_euler, fov_deg, aspect, frame_rect)
	return {"position": at_hi.position, "distance": hi, "fits": at_hi.fits}


## Where [param point] would be drawn (viewport pixels) with the camera at [param cam_position], without moving it.
## The rotation and field of view are the follow ones unless [param view_rotation] / [param fov_deg] are given.
## [constant Vector2.INF] when the point would be behind the camera.
func screen_point_from(cam_position: Vector3, point: Vector3, view_rotation: Vector3 = Vector3.INF,
		fov_deg: float = -1.0) -> Vector2:
	var rot: Vector3 = get_settings().view_rotation() if not view_rotation.is_finite() else view_rotation
	var view := Basis.from_euler(rot)
	var v: Vector3 = point - cam_position
	var z: float = v.dot(-view.z)
	if z <= 0.01:
		return Vector2.INF
	var tan_v: float = tan(deg_to_rad(fov if fov_deg <= 0.0 else fov_deg) * 0.5)
	var tan_h: float = tan_v * _aspect()
	var ndc := Vector2(v.dot(view.x) / (z * tan_h), v.dot(view.y) / (z * tan_v))
	var size: Vector2 = get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1920, 1080)
	return Vector2((ndc.x + 1.0) * 0.5 * size.x, (1.0 - ndc.y) * 0.5 * size.y)


## Places the camera [param d] metres back from the points' centre, shifted so their screen bounds are
## centred in [param frame_rect]. Returns {position, fits}.
static func _fit_at(points: Array[Vector3], d: float, rotation_euler: Vector3, fov_deg: float, aspect: float,
		frame_rect: Rect2) -> Dictionary:
	var view := Basis.from_euler(rotation_euler)
	var right: Vector3 = view.x
	var up: Vector3 = view.y
	var forward: Vector3 = -view.z
	var centre := Vector3.ZERO
	for p: Vector3 in points:
		centre += p
	centre /= float(points.size())
	var tan_v: float = tan(deg_to_rad(fov_deg) * 0.5)
	var tan_h: float = tan_v * aspect
	var cam: Vector3 = centre - forward * d
	# Wanted centre of the bounds in normalised device coordinates (y up).
	var want := Vector2(frame_rect.get_center().x * 2.0 - 1.0, 1.0 - frame_rect.get_center().y * 2.0)
	var box := Rect2()
	for step: int in 6:
		box = _project_bounds(points, cam, right, up, forward, tan_h, tan_v)
		if not box.size.is_finite():
			return {"position": cam, "fits": false}
		var err: Vector2 = want - box.get_center()
		# Moving the camera right moves everything left on screen (at depth ~d).
		cam -= right * (err.x * d * tan_h) + up * (err.y * d * tan_v)
	box = _project_bounds(points, cam, right, up, forward, tan_h, tan_v)
	# NDC spans 2 per screen; frame_rect is in screen fractions.
	var fits: bool = box.size.is_finite() and box.size.x * 0.5 <= frame_rect.size.x and box.size.y * 0.5 <= frame_rect.size.y
	return {"position": cam, "fits": fits}


static func _project_bounds(points: Array[Vector3], cam: Vector3, right: Vector3, up: Vector3, forward: Vector3,
		tan_h: float, tan_v: float) -> Rect2:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p: Vector3 in points:
		var v: Vector3 = p - cam
		var z: float = v.dot(forward)
		if z <= 0.1:
			return Rect2(Vector2.ZERO, Vector2.INF)
		var ndc := Vector2(v.dot(right) / (z * tan_h), v.dot(up) / (z * tan_v))
		lo = lo.min(ndc)
		hi = hi.max(ndc)
	return Rect2(lo, hi - lo)


func _aspect() -> float:
	if is_inside_tree():
		var rect: Rect2 = get_viewport().get_visible_rect()
		if rect.size.y > 0.0:
			return rect.size.x / rect.size.y
	return 16.0 / 9.0


func _follow_position() -> Vector3:
	return _position_over(_limited(target.global_position))


## Where the camera stands to follow [param feet].
func _position_over(feet: Vector3) -> Vector3:
	var s: CameraSettings = get_settings()
	if not exploring:
		return s.follow_position(feet, extra_distance, focus_shift)
	# The editor has no InputMode: its preview shows the desktop view.
	var touch: bool = not Engine.is_editor_hint() and InputMode.is_touch()
	var back: float = extra_distance + (float(pull_back.call(feet)) if pull_back.is_valid() else 0.0)
	return s.explore_position(feet, touch, _ahead) + focus_shift + s.back_direction() * back


## Eases the look-ahead towards what the target's walk asks for.
func _update_look_ahead(delta: float) -> void:
	var body: CharacterBody3D = target as CharacterBody3D
	if not exploring or body == null:
		return
	var s: CameraSettings = get_settings()
	_ahead = lerpf(_ahead, s.look_ahead(body.velocity.z), 1.0 - exp(-s.look_ahead_speed * delta))


func _limited(point: Vector3) -> Vector3:
	if follow_limit_x > 0.0:
		point.x = clampf(point.x, -follow_limit_x, follow_limit_x)
	return point


func _apply_lens() -> void:
	var s: CameraSettings = get_settings()
	fov = s.fov
	far = s.far
	rotation = s.view_rotation()


## Editor only: show the game view over [member editor_focus]. Assigns only on change, so an idle preview does
## not touch the scene.
func _preview_in_editor() -> void:
	if editor_focus == null or not is_inside_tree() or not editor_focus.is_inside_tree():
		return
	var s: CameraSettings = get_settings()
	if not is_equal_approx(fov, s.fov):
		fov = s.fov
	if not is_equal_approx(far, s.far):
		far = s.far
	if not rotation.is_equal_approx(s.view_rotation()):
		rotation = s.view_rotation()
	var wanted: Vector3 = _position_over(_limited(editor_focus.global_position * Vector3(1, 0, 1)))
	if not global_position.is_equal_approx(wanted):
		global_position = wanted


func _glide(to: Vector3, seconds: float) -> void:
	var s: CameraSettings = get_settings()
	await glide_to_pose(to, s.view_rotation(), s.fov, seconds)


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
