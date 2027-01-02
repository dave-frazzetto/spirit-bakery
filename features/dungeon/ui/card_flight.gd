class_name CardFlight
extends SubViewportContainer
## The rare card's flight in the level-up reveal: the card's back as a quad in a small 3D world of its own, so it has
## true perspective while it circles the viewer (the camera) and comes back to its slot. The only 3D in the reveal,
## and it renders only while a card flies (ADR level-up-offer-revealed-on-the-picker-s-own-cards).
##
## The view is drawn at a quarter of the size and enlarged without smoothing (`stretch_shrink`), so the flying card has
## the same large pixels as everything else.
##
## The quad starts and ends exactly where the 2D card lies: at [constant DISTANCE] one unit is [constant PIXELS] px.

const PIXELS := 100.0
## Seconds the last sparkles get after the landing.
const TRAIL_SECONDS := 0.9

@onready var _view: SubViewport = %View
@onready var _camera: Camera3D = %Camera
@onready var _card: MeshInstance3D = %Card
@onready var _trail: CPUParticles3D = %Trail

var _start: Vector2
var _distance: float = 9.0
var _turns: int = 1


func _ready() -> void:
	stop()


## Adds the flight to [param tween]. [param slot]: the card's rectangle on screen.
func add_flight(tween: Tween, slot: Rect2, seconds: float, turns: int, trail: Color) -> void:
	_distance = size.y / (2.0 * PIXELS * tan(deg_to_rad(_camera.fov) * 0.5))
	_start = (slot.get_center() - size * 0.5) * Vector2(1, -1) / PIXELS
	_turns = turns
	var quad: Vector2 = (_card.mesh as QuadMesh).size
	_card.scale = Vector3(slot.size.x / PIXELS / quad.x, slot.size.y / PIXELS / quad.y, 1.0)
	_trail.color = trail
	_pose(0.0)
	_card.visible = true
	show()
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_trail.restart()
	tween.tween_method(_pose, 0.0, 1.0, seconds)
	tween.tween_callback(_land)


## Draws the card and its trail once, so their shaders are compiled before the first rare ([method LevelReveal.warm_up]
## does it on a copy). Returns the materials.
func warm_up() -> Array[Material]:
	_card.visible = true
	show()
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_trail.restart()
	return [(_card.mesh as QuadMesh).material, (_trail.mesh as QuadMesh).material]


## Ends the flight at once.
func stop() -> void:
	_trail.emitting = false
	_card.visible = false
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	hide()


func is_flying() -> bool:
	return visible and _card.visible


func _land() -> void:
	_card.visible = false
	_trail.emitting = false
	# The last sparkles fade, then the 3D stops drawing (unless another card took off meanwhile).
	create_tween().tween_callback(func() -> void:
		if not _card.visible:
			stop()).set_delay(TRAIL_SECONDS)


## The card at [param progress] (0..1) of its way round the viewer: out to the right, behind, back in from the left.
func _pose(progress: float) -> void:
	# In the air: 0 in the slot, 1 on the circle.
	var air: float = smoothstep(0.0, 0.2, progress) * (1.0 - smoothstep(0.78, 1.0, progress))
	var eased: float = smoothstep(0.0, 1.0, progress)
	# Faster while nobody can see it.
	var round_trip: float = eased - 0.6 * sin(TAU * eased) / TAU
	var angle: float = atan2(_start.x, _distance) + TAU * _turns * round_trip
	var radius: float = lerpf(Vector2(_start.x, _distance).length(), _distance * 0.62, air)
	var height: float = lerpf(_start.y, 0.0, air) + sin(TAU * round_trip) * 1.1 * air
	_card.position = Vector3(sin(angle) * radius, height, -cos(angle) * radius)
	_card.rotation = Vector3(0.25 * air * cos(TAU * round_trip), -wrapf(angle, -PI, PI) * air, -0.4 * air * sin(TAU * round_trip))
	_trail.position = _card.position
	_trail.emitting = air > 0.02
