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

@export_group("Editor preview")
## In the editor the camera sits where it would be with the witch standing on this node (on the floor).
@export var editor_focus: Node3D
## A preview-only camera (room layouts): it removes itself when the game runs.
@export var editor_only: bool = false

var target: Node3D

var _following: bool = true
var _tween: Tween
var _settings: CameraSettings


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
	_following = true
	_apply_lens()
	if target != null:
		global_position = _follow_position()


## Stops following and stays where it is (until [method snap], [method frame_points] or [method release]).
func hold() -> void:
	_kill_tween()
	_following = false


## Glides so every point in [param points] (actor feet and heads) fits [member CameraSettings.frame_rect], centred and as
## close as it fits. Awaitable; [param seconds] <= 0 jumps.
func frame_points(points: Array[Vector3], seconds: float) -> void:
	_following = false
	var to: Vector3 = framing_position(points)
	await _glide(to, seconds)


## Eases back to the follow view, then follows again. Awaitable.
func release(seconds: float) -> void:
	if target != null:
		await _glide(_follow_position(), seconds)
	_following = true


## Camera position (same rotation as always) that fits [param points] in [member CameraSettings.frame_rect]: the
## smallest distance in [CameraSettings.frame_min_distance, CameraSettings.frame_max_distance] whose framing fits, with the points'
## screen bounds centred in the rect.
func framing_position(points: Array[Vector3]) -> Vector3:
	if points.is_empty():
		return global_position
	var lo: float = get_settings().frame_min_distance
	var hi: float = maxf(get_settings().frame_max_distance, lo)
	if _fit_at(points, lo).fits:
		return _fit_at(points, lo).position
	for i: int in 24:
		var mid: float = (lo + hi) * 0.5
		if _fit_at(points, mid).fits:
			hi = mid
		else:
			lo = mid
	return _fit_at(points, hi).position


## Where [param point] would be drawn (viewport pixels) with the camera at [param cam_position] and its
## usual rotation, without moving it. [constant Vector2.INF] when the point would be behind the camera.
func screen_point_from(cam_position: Vector3, point: Vector3) -> Vector2:
	var view := Basis.from_euler(get_settings().view_rotation())
	var v: Vector3 = point - cam_position
	var z: float = v.dot(-view.z)
	if z <= 0.01:
		return Vector2.INF
	var tan_v: float = tan(deg_to_rad(fov) * 0.5)
	var tan_h: float = tan_v * _aspect()
	var ndc := Vector2(v.dot(view.x) / (z * tan_h), v.dot(view.y) / (z * tan_v))
	var size: Vector2 = get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1920, 1080)
	return Vector2((ndc.x + 1.0) * 0.5 * size.x, (1.0 - ndc.y) * 0.5 * size.y)


## Places the camera [param d] metres back from the points' centre, shifted so their screen bounds are
## centred in [member CameraSettings.frame_rect]. Returns {position, fits}.
func _fit_at(points: Array[Vector3], d: float) -> Dictionary:
	var view := Basis.from_euler(get_settings().view_rotation())
	var right: Vector3 = view.x
	var up: Vector3 = view.y
	var forward: Vector3 = -view.z
	var centre := Vector3.ZERO
	for p: Vector3 in points:
		centre += p
	centre /= float(points.size())
	var tan_v: float = tan(deg_to_rad(fov) * 0.5)
	var tan_h: float = tan_v * _aspect()
	var frame_rect: Rect2 = get_settings().frame_rect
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
	return get_settings().follow_position(target.global_position, extra_distance, focus_shift)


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
	var wanted: Vector3 = s.follow_position(editor_focus.global_position * Vector3(1, 0, 1), extra_distance, focus_shift)
	if not global_position.is_equal_approx(wanted):
		global_position = wanted


func _glide(to: Vector3, seconds: float) -> void:
	_kill_tween()
	if seconds <= 0.0 or not is_inside_tree():
		global_position = to
		return
	_tween = create_tween()
	_tween.tween_property(self, ^"global_position", to, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await _tween.finished


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
