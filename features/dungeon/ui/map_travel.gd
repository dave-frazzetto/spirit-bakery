class_name MapTravel
extends Control
## The trip between two rooms on the dungeon map: after the witch walks through a door the map covers the screen,
## her token walks the line down from the room she left to the room she entered with the view following it, and the new
## room fades in. The host
## loads the new room while the map covers the screen ([method cover], then [method travel], then [method uncover]).
## Any key, click or tap hurries the trip. Presents only: it never changes the run.

## Seconds the map takes to cover the screen.
@export_range(0.0, 2.0, 0.05) var cover_seconds: float = 0.35
## Seconds the token rests on the room it left before setting off.
@export_range(0.0, 2.0, 0.05) var depart_hold_seconds: float = 0.25
## Seconds of the walk from one room to the next.
@export_range(0.1, 4.0, 0.05) var travel_seconds: float = 1.1
## Seconds the token rests on the new room before the room fades in.
@export_range(0.0, 2.0, 0.05) var arrive_hold_seconds: float = 0.4
## Seconds the map takes to fade away over the new room.
@export_range(0.0, 2.0, 0.05) var uncover_seconds: float = 0.4
## Hops the token makes on its way.
@export_range(0, 12) var hops: int = 4
## Height of each hop, in pixels.
@export_range(0.0, 80.0, 1.0) var hop_height: float = 22.0
## How far above a room's centre the token stands, in pixels (on the top edge of the room's icon).
@export_range(0.0, 200.0, 1.0) var token_rise: float = 135.0
## Speed factor of the rest of the trip once the player hurries it.
@export_range(1.0, 20.0, 0.5) var hurry_speed: float = 6.0

@onready var _overview: DungeonOverview = %Overview
@onready var _token: ArtView = %Token

## The trip's ends as map positions ([member MapNodeData.map_position]), so a resized window moves them along.
var _from: Vector2 = Vector2.ZERO
var _to: Vector2 = Vector2.ZERO
var _tween: Tween
var _hurried: bool = false

## A step (cover, travel, uncover) ended: its tween finished, or [method stop] cut it short.
signal _step_ended


func _ready() -> void:
	visible = false
	modulate.a = 0.0
	_overview.set_view_only()
	# The token lives on the map itself, so it can never drift from the rooms while the map scrolls.
	_token.font_size = TextStyle.px(TextStyle.Role.SMALL)
	_overview.hold(_token)


## Brings the map up over the screen with [param run] as it stands (the witch still in the room she leaves) and the
## token on that room. Awaitable.
func cover(run: RunState) -> void:
	_hurried = false
	visible = true
	_overview.open(run)
	_from = run.get_current_node().map_position
	_to = _from
	_walk(0.0)
	await _play(func(tween: Tween) -> void:
		tween.tween_property(self, ^"modulate:a", 1.0, cover_seconds))


## Walks the token to the run's current node (the host has entered it) and shows the map's new state when it
## arrives. Awaitable.
func travel(run: RunState) -> void:
	_to = run.get_current_node().map_position
	await _play(func(tween: Tween) -> void:
		tween.tween_interval(depart_hold_seconds)
		tween.tween_method(_walk, 0.0, 1.0, travel_seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_callback(_overview.show_run.bind(run))
		tween.tween_interval(arrive_hold_seconds))


## Fades the map away over the new room. Awaitable.
func uncover() -> void:
	await _play(func(tween: Tween) -> void:
		tween.tween_property(self, ^"modulate:a", 0.0, uncover_seconds))
	visible = false


## Hides the map at once (the run ended mid-trip).
func stop() -> void:
	if _tween != null:
		_tween.kill()
	visible = false
	modulate.a = 0.0
	_step_ended.emit()


func _input(event: InputEvent) -> void:
	if not visible or _hurried:
		return
	# Only a fresh press hurries: the movement key held through the door repeats as echoes, and Esc stays the menu's.
	var pressed: bool = (event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch \
		or event is InputEventJoypadButton) and event.is_pressed() and not event.is_echo()
	if not pressed or event.is_action(&"ui_cancel"):
		return
	_hurried = true
	if _tween != null and _tween.is_valid():
		_tween.set_speed_scale(hurry_speed)
	get_viewport().set_input_as_handled()


func _play(build: Callable) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.set_speed_scale(hurry_speed if _hurried else 1.0)
	build.call(_tween)
	_tween.finished.connect(_step_ended.emit)
	await _step_ended


func _walk(t: float) -> void:
	var lift: float = absf(sin(t * PI * float(hops))) * hop_height if hops > 0 else 0.0
	var at: Vector2 = _from.lerp(_to, t)
	_overview.look_at_point(at)
	_token.position = _overview.place_of(at) - _token.size * 0.5 - Vector2(0.0, lift + token_rise)
