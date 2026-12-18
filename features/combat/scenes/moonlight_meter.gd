class_name MoonlightMeter
extends PanelContainer
## The witch's Moonlight meter (PRD new-moonlight-meter FR-20, FR-23, FR-24), standing upright beside the sequence column:
## a moon icon, the number and the cap, and a bar that grows upwards with marks at [member ticks]. It shows only what the
## scene tells it: the value of the event playback ([method show_value]), never the live engine. While a card is held
## over the column the scene shows the play preview's value after the play ([method show_prediction]): a ghost level
## on the bar and the number beside an arrow. A +1 pulses the top of the bar; a paid spend gate flashes it
## ([method flash_paid]). Tweens are fire and forget, so the playback never waits on the meter.

## Moonlight values that get a mark on the bar (what a spender asks in a clean chain from empty: 2nd card 2, 3rd 5,
## 4th 9). Values at or above the cap are not drawn.
@export var ticks: Array[int] = [2, 5, 9]
## Fill of the bar.
@export var fill_color: Color = Color(1.0, 0.86, 0.4)
## Fill colour while the meter is at its cap.
@export var full_color: Color = Color(1.0, 0.95, 0.7)
## The empty part of the bar.
@export var track_color: Color = Color(0.08, 0.07, 0.13, 0.9)
@export var track_border_color: Color = Color(0.55, 0.5, 0.7)
## Marks not reached yet, and reached.
@export var tick_color: Color = Color(0.6, 0.58, 0.75)
@export var tick_reached_color: Color = Color(0.25, 0.15, 0.02)
@export_range(1.0, 8.0) var tick_width: float = 3.0
## How far (pixels) a mark reaches beyond the bar on each side.
@export_range(0.0, 20.0) var tick_overhang: float = 7.0
## Number colour with Moonlight, and at 0.
@export var value_color: Color = Color(1.0, 0.9, 0.55)
@export var empty_color: Color = Color(0.5, 0.52, 0.62)
@export_group("Preview")
## The ghost level of a play that would raise the meter, and the band a play would spend.
@export var ghost_color: Color = Color(1.0, 0.92, 0.6, 0.45)
@export var drain_color: Color = Color(0.85, 0.3, 0.35, 0.6)
## The predicted number's colour.
@export var prediction_color: Color = Color(0.7, 1.0, 0.75)
@export_group("Feedback")
## The glow on top of the fill when a resolution adds Moonlight, and how long it lasts.
@export var pulse_color: Color = Color(1.0, 1.0, 1.0, 0.85)
@export_range(0.05, 2.0) var pulse_seconds: float = 0.3
## Scale of the number on a gain (1.0 = none).
@export_range(1.0, 2.0) var pulse_scale: float = 1.25
## The flash over the whole bar when a spender pays, and how long it lasts.
@export var paid_flash_color: Color = Color(1.0, 0.95, 0.6, 0.9)
@export_range(0.05, 2.0) var paid_flash_seconds: float = 0.55
@export_group("")

@onready var _icon: MoonIcon = %Icon
@onready var _value_label: Label = %ValueLabel
@onready var _cap_label: Label = %CapLabel
@onready var _prediction_label: Label = %PredictionLabel
@onready var _bar: Control = %Bar

var _value: int = 0
## Most Moonlight the meter holds (0 = no cap: the bar is scaled to [member _scale_max]).
var _cap: int = 15
var _predicted: int = -1
## 0..1 glows, eased out by tweens.
var _pulse: float = 0.0:
	set(v):
		_pulse = v
		if _bar != null:
			_bar.queue_redraw()
var _flash: float = 0.0:
	set(v):
		_flash = v
		if _bar != null:
			_bar.queue_redraw()
var _pulse_tween: Tween
var _flash_tween: Tween
var _concealed: bool = false
var _shown_mouse_filter: Control.MouseFilter = Control.MOUSE_FILTER_PASS


func _ready() -> void:
	_shown_mouse_filter = mouse_filter
	_bar.draw.connect(_draw_bar)
	_value_label.resized.connect(func() -> void: _value_label.pivot_offset = _value_label.size * 0.5)
	_refresh()


## The cap shown and the bar's full height ([member CombatSettings.moonlight_cap]; 0 = none).
func set_cap(cap: int) -> void:
	_cap = maxi(0, cap)
	_refresh()


## Shows [param value]. With [param animate] a rise pulses the top of the bar and the number.
func show_value(value: int, animate: bool = false) -> void:
	var before: int = _value
	_value = maxi(0, value)
	_refresh()
	if animate and _value > before and is_inside_tree():
		if _pulse_tween != null and _pulse_tween.is_valid():
			_pulse_tween.kill()
		_pulse = 1.0
		_value_label.scale = Vector2.ONE * pulse_scale
		_pulse_tween = create_tween().set_parallel(true)
		_pulse_tween.tween_property(self, "_pulse", 0.0, pulse_seconds)
		_pulse_tween.tween_property(_value_label, "scale", Vector2.ONE, pulse_seconds).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


## A spend gate just paid: the bar flashes and the moon pops. Nothing when [param animate] is false.
func flash_paid(animate: bool = true) -> void:
	if not animate or not is_inside_tree():
		return
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash = 1.0
	_flash_tween = create_tween()
	_flash_tween.tween_property(self, "_flash", 0.0, paid_flash_seconds).set_ease(Tween.EASE_IN)
	_icon.pop(paid_flash_seconds * 0.7)


## The value the meter would read after the held card's play (a ghost level and "→ N"); -1 clears it.
func show_prediction(value: int) -> void:
	_predicted = value
	_refresh()


func clear_prediction() -> void:
	show_prediction(-1)


## Hides the meter (no draw, no tooltip) or shows it again; its place in the layout stays. While hidden every call
## ([method show_value], [method show_prediction], [method flash_paid]) is harmless.
func set_concealed(concealed: bool) -> void:
	_concealed = concealed
	modulate.a = 0.0 if concealed else 1.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE if concealed else _shown_mouse_filter


func is_concealed() -> bool:
	return _concealed


## The moon icon's global rectangle (the reveal pops it when the growth reaches it).
func get_icon_global_rect() -> Rect2:
	return _icon.get_global_rect()


## The moon icon pops.
func pop_icon(seconds: float, grow: float) -> void:
	_icon.pop(seconds, grow)


## The value shown (tests).
func get_shown_value() -> int:
	return _value


## The predicted value shown, -1 when none (tests).
func get_prediction() -> int:
	return _predicted


func _scale_max() -> int:
	if _cap > 0:
		return _cap
	var top: int = maxi(_value, _predicted)
	for t: int in ticks:
		top = maxi(top, t)
	return maxi(top, 1)


func _refresh() -> void:
	if not is_node_ready():
		return
	var full: bool = _cap > 0 and _value >= _cap
	var tint: Color = empty_color if _value <= 0 else (full_color if full else value_color)
	_value_label.text = str(_value)
	_value_label.add_theme_color_override(&"font_color", tint)
	_cap_label.text = "/ %d" % _cap if _cap > 0 else ""
	_cap_label.visible = _cap > 0
	_icon.state = MoonIcon.State.PLAIN if _value > 0 else MoonIcon.State.UNLIT
	var predicting: bool = _predicted >= 0
	_prediction_label.text = "→%d" % _predicted if predicting else ""
	_prediction_label.add_theme_color_override(&"font_color", prediction_color if _predicted >= _value else drain_color.lightened(0.3))
	tooltip_text = _tooltip()
	_bar.queue_redraw()


func _tooltip() -> String:
	var marks: PackedStringArray = []
	for t: int in ticks:
		if _cap <= 0 or t < _cap:
			marks.append(str(t))
	var cap_text: String = ", up to %d" % _cap if _cap > 0 else ""
	var text: String = "Moonlight: +1 every time one of your cards resolves, replays included%s. A card that says \"Spend N:\" pays N once, when it first resolves: with enough Moonlight it lights up and its paid effect fires on every replay; short, it stays unlit for good. Empties at the end of your turn." % cap_text
	if not marks.is_empty():
		text += " Marks at %s." % ", ".join(marks)
	return text


func _level_y(value: float, h: float) -> float:
	return h - clampf(value / float(_scale_max()), 0.0, 1.0) * h


func _draw_bar() -> void:
	var w: float = _bar.size.x
	var h: float = _bar.size.y
	if w <= 0.0 or h <= 0.0:
		return
	var track := Rect2(Vector2.ZERO, _bar.size)
	_bar.draw_rect(track, track_color)
	var full: bool = _cap > 0 and _value >= _cap
	var top: float = _level_y(_value, h)
	if _value > 0:
		_bar.draw_rect(Rect2(0.0, top, w, h - top), full_color if full else fill_color)
	if _predicted >= 0 and _predicted != _value:
		var ghost_top: float = _level_y(_predicted, h)
		if _predicted > _value:
			_bar.draw_rect(Rect2(0.0, ghost_top, w, top - ghost_top), ghost_color)
		else:
			_bar.draw_rect(Rect2(0.0, top, w, ghost_top - top), drain_color)
		_bar.draw_line(Vector2(-tick_overhang, ghost_top), Vector2(w + tick_overhang, ghost_top), prediction_color, 3.0)
	if _pulse > 0.0 and _value > 0:
		var band: float = minf(18.0, h - top)
		_bar.draw_rect(Rect2(0.0, top, w, band), Color(pulse_color, pulse_color.a * _pulse))
	for t: int in ticks:
		if t <= 0 or (_cap > 0 and t >= _cap):
			continue
		var y: float = _level_y(t, h)
		var reached: bool = _value >= t
		_bar.draw_line(Vector2(-tick_overhang, y), Vector2(w + tick_overhang, y), tick_reached_color if reached else tick_color, tick_width)
	if _flash > 0.0:
		_bar.draw_rect(track.grow(4.0), Color(paid_flash_color, paid_flash_color.a * _flash))
	_bar.draw_rect(track, track_border_color, false, 2.0)
