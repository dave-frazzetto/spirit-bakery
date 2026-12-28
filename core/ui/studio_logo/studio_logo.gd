class_name StudioLogo
extends Control
## The first screen of every launch: the logo of the studio, Fika Palace. The camera starts at the foot of the tower,
## climbs slowly, then faster and faster, stops at the tea room at the top and moves in a little on the name. Then the
## screen goes black and the boot notice (the cauldron and the loading) follows. A key, a click or a touch skips to the
## black. With "Disable camera movements" on, the picture stands still on the name. Never saved, reads no save.

## The scene that follows the logo.
@export var next_scene: StringName = &"boot_notice"
## Seconds the picture takes to come out of the black.
@export var fade_in_sec: float = 0.8
## Seconds the camera rests at the foot of the tower before it climbs.
@export var foot_hold_sec: float = 0.7
## Seconds of the climb from the foot to the tea room.
@export var climb_sec: float = 4.5
## How far up the camera is (0 = foot, 1 = tea room) over the time of the climb (0..1).
@export var climb_curve: Curve
## The point of the picture, in its pixels, at the centre of the screen when the climb ends.
@export var room_focus: Vector2 = Vector2(865, 540)
## The point of the picture, in its pixels, at the centre of the screen when the camera has moved in.
@export var name_focus: Vector2 = Vector2(850, 440)
## Seconds the camera takes to move in on the name.
@export var zoom_sec: float = 1.6
## How much bigger the picture is once the camera has moved in.
@export_range(1.0, 3.0, 0.05) var zoom: float = 1.3
## Seconds the name stays before the screen goes black.
@export var name_hold_sec: float = 1.6
## Seconds of the fade to black.
@export var fade_out_sec: float = 0.7
## Seconds the screen stays black before the next scene.
@export var black_hold_sec: float = 0.2

var _climb: float = 0.0
var _zoomed: float = 0.0
var _leaving: bool = false
var _tween: Tween

@onready var _tower: Sprite2D = %Tower
@onready var _fade: ColorRect = %Fade


func _ready() -> void:
	resized.connect(_frame)
	_fade.modulate.a = 1.0
	_tween = create_tween()
	_tween.tween_property(_fade, "modulate:a", 0.0, fade_in_sec)
	if PlayerSettings.disable_camera_movements:
		_climb = 1.0
		_zoomed = 1.0
	else:
		_tween.tween_interval(foot_hold_sec)
		_tween.tween_method(_set_climb, 0.0, 1.0, climb_sec)
		_tween.tween_method(_set_zoomed, 0.0, 1.0, zoom_sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_interval(name_hold_sec)
	_tween.tween_callback(_leave)
	_frame()


func _set_climb(value: float) -> void:
	_climb = value
	_frame()


func _set_zoomed(value: float) -> void:
	_zoomed = value
	_frame()


## Places the picture so that the point the camera looks at is at the centre of the screen, whatever its shape.
func _frame() -> void:
	var picture: Vector2 = _tower.texture.get_size()
	var foot := Vector2(picture.x * 0.5, picture.y - size.y * 0.5)
	var up: float = climb_curve.sample_baked(_climb) if climb_curve != null else _climb * _climb * _climb
	var focus: Vector2 = foot.lerp(room_focus, up).lerp(name_focus, _zoomed)
	var scale_now: float = lerpf(1.0, zoom, _zoomed)
	_tower.scale = Vector2(scale_now, scale_now)
	_tower.position = size * 0.5 - focus * scale_now


func _input(event: InputEvent) -> void:
	var skip: bool = false
	if event is InputEventKey:
		skip = (event as InputEventKey).pressed and not (event as InputEventKey).echo
	elif event is InputEventMouseButton:
		skip = (event as InputEventMouseButton).pressed
	elif event is InputEventScreenTouch:
		skip = (event as InputEventScreenTouch).pressed
	if skip:
		get_viewport().set_input_as_handled()
		_leave()


## Fades to black and routes to the next scene, once.
func _leave() -> void:
	if _leaving or not is_inside_tree():
		return
	_leaving = true
	if _tween != null:
		_tween.kill()
	var tween: Tween = create_tween()
	tween.tween_property(_fade, "modulate:a", 1.0, fade_out_sec * (1.0 - _fade.modulate.a))
	tween.tween_interval(black_hold_sec)
	await tween.finished
	SceneRouter.goto(next_scene)
