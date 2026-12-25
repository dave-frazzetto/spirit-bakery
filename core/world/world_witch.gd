class_name WorldWitch
extends CharacterBody3D
## The witch walking a dungeon room: keyboard movement on the ground plane
## (Input Map actions move_left / move_right / move_up / move_down). She only moves
## while [member input_enabled]; the room world turns it off during fights and overlays.
## She owns her facing (eight directions, [Facing8]): walking she faces the way she goes, standing she keeps the last
## one (she starts facing front). Hosts turn her with [method face] / [method face_point].

@export_range(0.5, 20.0, 0.1) var speed: float = 5.5
## How fast she reaches full speed and stops (metres per second squared).
@export_range(1.0, 200.0, 1.0) var acceleration: float = 45.0
## Her drawn frames and turning tunables.
@export var look: WitchLook

var input_enabled: bool = false

var _facing: Facing8.Dir = Facing8.Dir.FRONT
var _walking: bool = false
## Seconds a single half of the diagonal she faces has been held (see [method Facing8.is_diagonal_release]).
var _release_seconds: float = 0.0

@onready var _visual: PlaceholderBillboard = $Visual


func _ready() -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	collision_layer = WorldLayers.WITCH
	collision_mask = WorldLayers.SOLID
	# Before the frames, so the billboard's first animation is already hers.
	_show_facing()
	if look != null:
		_visual.sprite_frames = look.sprite_frames


func _physics_process(delta: float) -> void:
	var dir := Vector2.ZERO
	if input_enabled:
		dir = Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	var wanted := Vector3(dir.x, 0.0, dir.y) * speed
	velocity = velocity.move_toward(wanted, acceleration * delta)
	if velocity.length_squared() > 0.0001:
		move_and_slide()
		global_position.y = 0.0
	var was_walking: bool = _walking
	_walking = velocity.length() > _walk_threshold()
	# The push decides the facing (also into a wall); without one she keeps it while she glides to a stop.
	if dir != Vector2.ZERO:
		_turn_towards(dir, delta)
	else:
		_release_seconds = 0.0
	_show_facing(was_walking and _walking)


func stop() -> void:
	velocity = Vector3.ZERO
	_walking = false
	_release_seconds = 0.0
	_show_facing()


## Turns her to [param direction] (she keeps it until she walks or is turned again).
func face(direction: Facing8.Dir) -> void:
	_facing = direction
	_release_seconds = 0.0
	_show_facing()


## Turns her to the nearest direction of [param vector] on the ground (x, z); a zero vector changes nothing.
func face_vector(vector: Vector2) -> void:
	face(Facing8.from_vector(vector, _facing))


## Turns her towards [param point] (world position).
func face_point(point: Vector3) -> void:
	var to: Vector3 = point - (global_position if is_inside_tree() else position)
	face_vector(Vector2(to.x, to.z))


func get_facing() -> Facing8.Dir:
	return _facing


func get_visual() -> PlaceholderBillboard:
	return _visual


## Faces the pushed direction [param dir]; from a diagonal, one of its halves only after it was held a moment.
func _turn_towards(dir: Vector2, delta: float) -> void:
	var next: Facing8.Dir = Facing8.from_vector(dir, _facing, look.stickiness_degrees if look != null else 0.0)
	if look != null and Facing8.is_diagonal_release(_facing, next):
		_release_seconds += delta
		if _release_seconds < look.diagonal_release_seconds:
			return
	_release_seconds = 0.0
	_facing = next


func _walk_threshold() -> float:
	return look.walk_speed_threshold if look != null else 0.0


## Puts the animation of her facing and gait on the billboard.
## [param in_step] keeps the walk's current frame (she turns while walking).
func _show_facing(in_step: bool = false) -> void:
	if _visual == null or look == null or look.sprite_frames == null:
		return
	var anim: StringName = Facing8.animation_name(Facing8.ANIM_WALK if _walking else Facing8.ANIM_IDLE, _facing)
	_visual.flip_h = Facing8.is_mirrored(_facing)
	if in_step and anim != _visual.idle_animation:
		_visual.turn_idle_animation(anim)
	else:
		_visual.idle_animation = anim
	if look.sprite_frames.has_animation(anim):
		var drawn: float = look.sprite_frames.get_animation_speed(anim)
		if drawn > 0.0:
			_visual.animation_speed_scale = (look.walk_fps if _walking else look.idle_fps) / drawn
