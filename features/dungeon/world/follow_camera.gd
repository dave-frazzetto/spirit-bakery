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
## Where the centre of a framed fight sits, as a fraction of the screen height from the top.
@export_range(0.1, 0.5, 0.01) var frame_screen_y: float = 0.38
## Half of the screen height (fraction) the framed group may span vertically.
@export_range(0.05, 0.5, 0.01) var frame_band: float = 0.2
## Extra metres kept left and right of the framed actors.
@export_range(0.0, 6.0, 0.1) var frame_margin: float = 1.2
## Extra metres kept in front of and behind the framed actors.
@export_range(0.0, 6.0, 0.1) var frame_depth_margin: float = 0.2
## Height of the actors counted in the framing, in metres.
@export_range(0.0, 4.0, 0.1) var frame_actor_height: float = 0.9
@export_range(3.0, 40.0, 0.5) var frame_min_distance: float = 8.0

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


## Glides so every point in [param points] (actor feet) is in view in the upper part of
## the screen. Awaitable; [param seconds] <= 0 jumps.
func frame_points(points: Array[Vector3], seconds: float) -> void:
	_following = false
	var to: Vector3 = framing_position(points)
	await _glide(to, seconds)


## Eases back to the follow view, then follows again. Awaitable.
func release(seconds: float) -> void:
	if target != null:
		await _glide(_follow_position(), seconds)
	_following = true


## Camera position that frames [param points] (same rotation as always).
func framing_position(points: Array[Vector3]) -> Vector3:
	if points.is_empty():
		return global_position
	var lo := Vector3(INF, 0, INF)
	var hi := Vector3(-INF, 0, -INF)
	for p: Vector3 in points:
		lo = Vector3(minf(lo.x, p.x), 0, minf(lo.z, p.z))
		hi = Vector3(maxf(hi.x, p.x), 0, maxf(hi.z, p.z))
	var centre := Vector3((lo.x + hi.x) * 0.5, focus_offset.y, (lo.z + hi.z) * 0.5)
	var half_w: float = (hi.x - lo.x) * 0.5 + frame_margin
	var half_d: float = (hi.z - lo.z) * 0.5 + frame_depth_margin
	var p: float = deg_to_rad(pitch_degrees)
	var tan_v: float = tan(deg_to_rad(fov) * 0.5)
	var aspect: float = 16.0 / 9.0
	if is_inside_tree():
		var rect: Rect2 = get_viewport().get_visible_rect()
		if rect.size.y > 0.0:
			aspect = rect.size.x / rect.size.y
	var tan_h: float = tan_v * aspect
	var d_w: float = half_w / (tan_h * 0.85)
	# Vertical extent on screen: ground depth seen at the pitch plus the sprites' height.
	var d_h: float = (half_d * sin(p) + frame_actor_height * cos(p)) / (frame_band * 2.0 * tan_v)
	var d: float = maxf(frame_min_distance, maxf(d_w, d_h))
	# Shift the look-at point towards the camera so the centre lands at frame_screen_y.
	var k: float = (0.5 - frame_screen_y) * 2.0 * tan_v
	var s: float = k * d / maxf(sin(p) - k * cos(p), 0.05)
	var look_at_point: Vector3 = centre + Vector3(0, 0, s)
	return look_at_point + Vector3(0, sin(p), cos(p)) * d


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
