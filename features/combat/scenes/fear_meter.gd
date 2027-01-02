class_name FearMeter
extends PanelContainer
## Oni's Fear meter, standing where Obi's Moonlight meter stands: a ghost, the Fear as a big number, "/ cap" and a bar
## with a cell per unit ([MeterCells]). No locked room. It shows only what the scene tells it ([method show_fear]: the event
## playback). While a card is held over the column it shows its play ([method show_play_preview]): the slice it would
## spend, or "needs N" with a line at that height. Colours are from the project palette.

## Fill of the bar, and while it is full.
@export var fill_color: Color = Color8(138, 82, 204)
@export var full_color: Color = Color8(195, 155, 240)
@export var light_color: Color = Color8(195, 155, 240)
@export var dark_color: Color = Color8(84, 49, 140)
## An empty cell.
@export var track_color: Color = Color8(20, 16, 31)
@export var value_color: Color = Color8(232, 230, 245)
@export var empty_color: Color = Color8(180, 179, 189)
## The slice a held card would spend.
@export var spend_color: Color = Color8(255, 181, 208)
## The line at the height a held card needs, and its "needs N".
@export var need_color: Color = Color8(255, 138, 102)
## The big padlock while the Fear cannot be spent ([method set_spend_lock]), and its outline and veil.
@export var spend_lock_color: Color = Color8(224, 64, 58)
@export var spend_lock_outline: Color = Color8(20, 16, 31)
## Scale of the number on a gain (1.0 = none) and how long the pulse lasts.
@export_range(1.0, 2.0) var pulse_scale: float = 1.3
@export_range(0.05, 2.0) var pulse_seconds: float = 0.3

@onready var _icon: TextureRect = %Icon
@onready var _value_label: Label = %ValueLabel
@onready var _cap_label: Label = %CapLabel
@onready var _prediction_label: Label = %PredictionLabel
@onready var _bar: Control = %Bar

var _value: int = 0
var _cap: int = 10
var _per_sacrifice: int = 0
var _preview_spend: int = 0
var _preview_need: int = 0
var _predicted: int = -1
var _pulse_tween: Tween
## Why no card can spend from the meter now; empty = it can.
var _spend_lock: String = ""


func _ready() -> void:
	_bar.draw.connect(_draw_bar)
	_value_label.resized.connect(func() -> void: _value_label.pivot_offset = _value_label.size * 0.5)
	_refresh()


## [param per_sacrifice]: Fear each health sacrifice gives (for the tooltip; 0 = not mentioned).
func set_cap(cap: int, per_sacrifice: int = 0) -> void:
	_cap = maxi(1, cap)
	_per_sacrifice = per_sacrifice
	_refresh()


## Shows [param value] Fear; with [param animate] a gain pulses the number.
func show_fear(value: int, animate: bool = false) -> void:
	var gained: bool = value > _value
	_value = maxi(0, value)
	_refresh()
	if not animate or not gained or not is_inside_tree():
		return
	if _pulse_tween != null and _pulse_tween.is_valid():
		_pulse_tween.kill()
	_value_label.scale = Vector2.ONE * pulse_scale
	_pulse_tween = create_tween()
	_pulse_tween.tween_property(_value_label, "scale", Vector2.ONE, pulse_seconds).set_ease(Tween.EASE_OUT)


## The held card's play: what it would spend, or what it asks and cannot pay. Null clears it.
func show_play_preview(preview: PlayOutcomePreview) -> void:
	_preview_spend = 0
	_preview_need = 0
	_predicted = -1
	if preview != null:
		_predicted = preview.fear_after
		_preview_spend = maxi(0, preview.fear_before - preview.fear_after)
		_preview_need = preview.moonlight_needed
	_refresh()


## The same lock as [method MoonlightMeter.set_spend_lock].
func set_spend_lock(reason: String) -> void:
	if reason != _spend_lock:
		_spend_lock = reason
		_refresh()


func is_spend_locked() -> bool:
	return not _spend_lock.is_empty()


func get_shown_value() -> int:
	return _value


## "→ 1", "needs 3", or empty (tests).
func get_prediction_text() -> String:
	return _prediction_label.text if is_node_ready() else ""


func _refresh() -> void:
	if not is_node_ready():
		return
	var full: bool = _value >= _cap
	_value_label.text = str(_value)
	_value_label.add_theme_color_override(&"font_color", empty_color if _value <= 0 else (full_color if full else value_color))
	_cap_label.text = "/ %d" % _cap
	_icon.modulate = empty_color if _value <= 0 or is_spend_locked() else full_color
	var text: String = ""
	var colour: Color = value_color
	if _preview_need > 0:
		text = "needs %d" % _preview_need
		colour = need_color
	elif _preview_spend > 0:
		text = "→ %d" % _predicted
		colour = spend_color
	_prediction_label.text = text
	_prediction_label.add_theme_color_override(&"font_color", colour)
	var from_sacrifice: String = " and +%d each time you pay health for mana" % _per_sacrifice if _per_sacrifice > 0 else ""
	# One sentence per line: the mouse tooltip does not wrap, and in one line it ran off the screen.
	tooltip_text = ("Fear: +1 for each enemy hit that takes your health%s, up to %d.\nKept between turns.\nA card that spends it "
			+ "pays once, when it is played, and works on every replay.") % [from_sacrifice, _cap]
	if is_spend_locked():
		tooltip_text = "%s\n%s" % [_spend_lock, tooltip_text]
	_bar.queue_redraw()


func _draw_bar() -> void:
	if _bar.size.x <= 0.0 or _bar.size.y <= 0.0:
		return
	var cells := MeterCells.new(_bar, _bar.size, _cap)
	cells.fill(0, _cap, track_color)
	cells.fill(0, _value, full_color if _value >= _cap else fill_color, light_color, dark_color)
	if _preview_spend > 0:
		cells.fill(_value - _preview_spend, _value, spend_color)
	if _preview_need > 0:
		cells.line(_preview_need, need_color)
	if is_spend_locked():
		LockGlyph.draw_spend_lock(_bar, Rect2(Vector2.ZERO, cells.size), spend_lock_color, spend_lock_outline)
