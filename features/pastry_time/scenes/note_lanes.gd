class_name NoteLanes
extends Control
## The converging lines of the rhythm game (Night Shift SDD 12.4, 13.5). Fills the screen; for every note two
## lines start at the left and right edges [member lead_beats] before the note and meet at the target point
## exactly on the note's beat, at constant speed. The scene feeds it the song beat from the audio clock every
## frame ([method set_beat]); positions are pure functions of that beat ([method RhythmTiming.lane_progress]).

## Where the lines meet, relative to the centre of this control.
@export var target_offset: Vector2 = Vector2.ZERO
## Distance from the screen edge where lines appear.
@export var edge_margin: float = 40.0
@export var line_height: float = 150.0
@export var line_width: float = 10.0
## Colour of scored-note lines and of calibration (warm-up) lines.
@export var note_color: Color = Color(1.0, 0.78, 0.42)
@export var calibration_color: Color = Color(0.62, 0.8, 1.0)
## The faint track the lines travel along.
@export var track_color: Color = Color(1.0, 0.9, 0.75, 0.08)
@export var track_height: float = 70.0
## Beats after the meeting point during which a line fades out.
@export_range(0.0, 2.0) var fade_beats: float = 0.25

var lead_beats: float = 2.0
var _beats: PackedFloat32Array = PackedFloat32Array()
var _calibration_count: int = 0
var _hidden: Dictionary[int, bool] = {}
var _now: float = -INF


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## [param beats]: every note's song beat in order; the first [param calibration_count] are warm-up beats.
func setup(beats: PackedFloat32Array, calibration_count: int, p_lead_beats: float) -> void:
	_beats = beats
	_calibration_count = calibration_count
	lead_beats = p_lead_beats
	_hidden.clear()
	queue_redraw()


func set_beat(beat: float) -> void:
	_now = beat
	queue_redraw()


## Stops drawing note [param index] (it was hit).
func hide_note(index: int) -> void:
	_hidden[index] = true
	queue_redraw()


func show_note(index: int) -> void:
	_hidden.erase(index)
	queue_redraw()


func is_hidden(index: int) -> bool:
	return _hidden.has(index)


func target() -> Vector2:
	return size * 0.5 + target_offset


## Lines on screen right now (for tests and screenshots).
func visible_count() -> int:
	var count: int = 0
	for i: int in _beats.size():
		if _is_drawn(i):
			count += 1
	return count


func _is_drawn(i: int) -> bool:
	if _hidden.has(i):
		return false
	var p: float = RhythmTiming.lane_progress(_beats[i], _now, lead_beats)
	return p >= 0.0 and p <= 1.0 + fade_beats / maxf(0.001, lead_beats)


func _draw() -> void:
	var meet: Vector2 = target()
	draw_rect(Rect2(0.0, meet.y - track_height * 0.5, size.x, track_height), track_color)
	var travel: float = meet.x - edge_margin
	for i: int in _beats.size():
		if not _is_drawn(i):
			continue
		var p: float = RhythmTiming.lane_progress(_beats[i], _now, lead_beats)
		var color: Color = calibration_color if i < _calibration_count else note_color
		var alpha: float = clampf(p / 0.12, 0.0, 1.0)
		if p > 1.0:
			alpha = 1.0 - (p - 1.0) / (fade_beats / maxf(0.001, lead_beats))
		color.a *= clampf(alpha, 0.0, 1.0)
		var d: float = (1.0 - p) * travel
		var grow: float = lerpf(0.7, 1.0, clampf(p, 0.0, 1.0))
		_line(Vector2(meet.x - d, meet.y), color, grow)
		_line(Vector2(meet.x + d, meet.y), color, grow)


func _line(at: Vector2, color: Color, grow: float) -> void:
	var h: float = line_height * grow
	var glow: Color = color
	glow.a *= 0.25
	draw_rect(Rect2(at.x - line_width * 1.6, at.y - h * 0.5 - 6.0, line_width * 3.2, h + 12.0), glow)
	draw_rect(Rect2(at.x - line_width * 0.5, at.y - h * 0.5, line_width, h), color)
	draw_circle(Vector2(at.x, at.y - h * 0.5), line_width * 0.5, color)
	draw_circle(Vector2(at.x, at.y + h * 0.5), line_width * 0.5, color)
