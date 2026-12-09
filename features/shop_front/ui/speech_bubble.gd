class_name SpeechBubble
extends PanelContainer
## A customer's speech bubble on the shop front: a rounded panel with a tail pointing down at the speaker. The
## host places it each frame with [method point_at] (screen position of the speaker's head). Presentation only.

enum Mood { NEUTRAL, HAPPY, SAD }

@export var neutral_color: Color = Color(0.98, 0.95, 0.88)
@export var happy_color: Color = Color(0.9, 1.0, 0.82)
@export var sad_color: Color = Color(0.78, 0.84, 0.95)
@export var border_color: Color = Color(0.25, 0.17, 0.12)
## Height of the tail in pixels.
@export_range(4.0, 60.0, 1.0) var tail_height: float = 18.0
## Where the tail leaves the bubble, as a share of its width from the centre (positive: right of centre, so the
## bubble leans left of its speaker). Lets two neighbours' bubbles lean apart.
@export_range(-0.4, 0.4, 0.01) var tail_shift: float = 0.0:
	set(value):
		tail_shift = value
		queue_redraw()

var _style: StyleBoxFlat

@onready var _label: Label = %Text


func _ready() -> void:
	_style = (get_theme_stylebox(&"panel") as StyleBoxFlat).duplicate() as StyleBoxFlat
	add_theme_stylebox_override(&"panel", _style)
	pivot_offset = Vector2(_tail_x(), size.y)


## Shows [param text] in the colours of [param mood] and pops in.
func say(text: String, mood: Mood = Mood.NEUTRAL) -> void:
	if not is_node_ready():
		await ready
	_label.text = text
	_style.bg_color = _mood_color(mood)
	_style.border_color = border_color
	reset_size()
	scale = Vector2.ONE * 0.2
	create_tween().tween_property(self, ^"scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	queue_redraw()


func text() -> String:
	return _label.text


## Puts the tail's tip on [param screen_point].
func point_at(screen_point: Vector2) -> void:
	pivot_offset = Vector2(_tail_x(), size.y + tail_height)
	position = screen_point - Vector2(_tail_x(), size.y + tail_height)


## Fades out and frees itself.
func dismiss(seconds: float = 0.2) -> void:
	if seconds <= 0.0 or not is_inside_tree():
		queue_free()
		return
	var tween: Tween = create_tween()
	tween.tween_property(self, ^"modulate:a", 0.0, seconds)
	tween.tween_callback(queue_free)


func _draw() -> void:
	if _style == null:
		return
	var mid: float = _tail_x()
	var w: float = tail_height * 0.8
	var tail := PackedVector2Array([Vector2(mid - w, size.y - 3.0), Vector2(mid + w, size.y - 3.0),
			Vector2(mid, size.y + tail_height)])
	draw_colored_polygon(tail, _style.bg_color)
	draw_line(tail[1], tail[2], border_color, 3.0, true)
	draw_line(tail[2], tail[0], border_color, 3.0, true)


func _tail_x() -> float:
	return size.x * (0.5 + tail_shift)


func _mood_color(mood: Mood) -> Color:
	match mood:
		Mood.HAPPY:
			return happy_color
		Mood.SAD:
			return sad_color
	return neutral_color
