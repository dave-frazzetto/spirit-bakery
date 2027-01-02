class_name SpeechBubble
extends PanelContainer
## A customer's speech bubble on the shop front: a bubble of the UI set with a stepped tail pointing down at the speaker. The
## host places it each frame with [method point_at] (screen position of the speaker's head). Presentation only.

enum Mood { NEUTRAL, HAPPY, SAD }

## The kind of panel of each mood, and the palette colour of its paper (the tail is drawn with it).
const KINDS: Dictionary[Mood, StringName] = {Mood.NEUTRAL: &"PanelBubble", Mood.HAPPY: &"PanelBubbleHappy", Mood.SAD: &"PanelBubbleSad"}
const PAPERS: Dictionary[Mood, String] = {Mood.NEUTRAL: "Witch white light", Mood.HAPPY: "Green light", Mood.SAD: "Neutral light"}

## Height of the tail in pixels.
@export_range(4.0, 60.0, 4.0) var tail_height: float = 16.0
## Where the tail leaves the bubble, as a share of its width from the centre (positive: right of centre, so the
## bubble leans left of its speaker). Lets two neighbours' bubbles lean apart.
@export_range(-0.4, 0.4, 0.01) var tail_shift: float = 0.0:
	set(value):
		tail_shift = value
		queue_redraw()

var _mood: Mood = Mood.NEUTRAL
var _batch := PixelBatch.new()

@onready var _label: Label = %Text


func _ready() -> void:
	_label.add_theme_color_override(&"font_color", PixelBatch.colour("Bakery warm dark"))
	_set_mood(_mood)
	pivot_offset = Vector2(_tail_x(), size.y)


## Shows [param text] in the colours of [param mood] and pops in.
func say(text: String, mood: Mood = Mood.NEUTRAL) -> void:
	if not is_node_ready():
		await ready
	_label.text = text
	_set_mood(mood)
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
	var px: float = PixelBatch.PIXEL
	var left: float = PixelBatch.snap(_tail_x()) - px * 0.5
	var bottom: float = PixelBatch.snap(size.y)
	# A flight of steps down to the tip, one drawn pixel each, over the bubble's lower edge.
	for step: int in roundi(tail_height / px) + 1:
		var half: float = maxf(tail_height - px * step, 0.0)
		var y: float = bottom + px * (step - 1)
		_batch.add_rect(Rect2(left - half - px, y, (half + px) * 2.0 + px, px), PixelBatch.colour("Neutral dark"))
		if half > 0.0:
			_batch.add_rect(Rect2(left - half, y, half * 2.0 + px, px), PixelBatch.colour(PAPERS[_mood]))
	_batch.draw_on(self)


func _set_mood(mood: Mood) -> void:
	_mood = mood
	theme_type_variation = KINDS[mood]
	queue_redraw()


func _tail_x() -> float:
	return size.x * (0.5 + tail_shift)
