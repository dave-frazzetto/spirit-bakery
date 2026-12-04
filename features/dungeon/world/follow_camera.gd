class_name FollowCamera
extends Camera3D
## The room camera (SDD 5, 7): perspective, fixed tilt, no yaw. It follows
## [member target] smoothly while exploring, glides to frame a fight in the
## upper part of the screen (above the card UI) and eases back afterwards.

@export_range(20.0, 85.0, 0.5) var pitch_degrees: float = 52.0
## Distance from the followed point while exploring, in metres.
@export_range(3.0, 60.0, 0.5) var distance: float = 16.0
## Higher = snappier follow.
@export_range(0.5, 30.0, 0.1) var follow_speed: float = 6.0
## The followed point relative to the target (look a little above the feet).
@export var focus_offset: Vector3 = Vector3(0, 0.6, -1.5)
## Screen area (fractions of the viewport) the framed actors' bodies, feet to head, must fit in during a
## fight: right of the overlay's sequence column, below the top bar plus the enemies' badges (which stand on
## their heads) and above the hand band minus the witch's and Obi's badges (which hang under their feet).
## The group is centred in it, as close as it fits. The right edge leaves half a badge width free, so the
## last enemy's badge stays on screen.
@export var frame_rect: Rect2 = Rect2(0.2, 0.26, 0.68, 0.40)
## Closest and farthest camera distance (metres from the group's centre) for a framed fight.
@export_range(2.0, 40.0, 0.5) var frame_min_distance: float = 6.0
@export_range(5.0, 120.0, 0.5) var frame_max_distance: float = 60.0

var target: Node3D

var _following: bool = true
var _tween: Tween


func _ready() -> void:
	rotation = Vector3(-deg_to_rad(pitch_degrees), 0.0, 0.0)


func _process(delta: float) -> void:
	if not _following or target == null:
		return
	var wanted: Vector3 = _follow_position()
	global_position = global_position.lerp(wanted, 1.0 - exp(-follow_speed * delta))


func is_following() -> bool:
	return _following


## Jumps to the follow view at once (room entry, teleports).
func snap() -> void:
	_kill_tween()
	_following = true
	rotation = Vector3(-deg_to_rad(pitch_degrees), 0.0, 0.0)
	if target != null:
		global_position = _follow_position()


## Stops following and stays where it is (until [method snap], [method frame_points] or [method release]).
func hold() -> void:
	_kill_tween()
	_following = false


## Glides so every point in [param points] (actor feet and heads) fits [member frame_rect], centred and as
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


## Camera position (same rotation as always) that fits [param points] in [member frame_rect]: the
## smallest distance in [frame_min_distance, frame_max_distance] whose framing fits, with the points'
## screen bounds centred in the rect.
func framing_position(points: Array[Vector3]) -> Vector3:
	if points.is_empty():
		return global_position
	var lo: float = frame_min_distance
	var hi: float = maxf(frame_max_distance, lo)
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
	var view := Basis.from_euler(Vector3(-deg_to_rad(pitch_degrees), 0.0, 0.0))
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
## centred in [member frame_rect]. Returns {position, fits}.
func _fit_at(points: Array[Vector3], d: float) -> Dictionary:
	var view := Basis.from_euler(Vector3(-deg_to_rad(pitch_degrees), 0.0, 0.0))
	var right: Vector3 = view.x
	var up: Vector3 = view.y
	var forward: Vector3 = -view.z
	var centre := Vector3.ZERO
	for p: Vector3 in points:
		centre += p
	centre /= float(points.size())
	var tan_v: float = tan(deg_to_rad(fov) * 0.5)
	var tan_h: float = tan_v * _aspect()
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
	var p: float = deg_to_rad(pitch_degrees)
	return target.global_position + focus_offset + Vector3(0, sin(p), cos(p)) * distance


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
