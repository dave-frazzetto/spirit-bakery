class_name BakingMeterView
extends Control
## The baking meter bar (Night Shift SDD 12.5b, 14.2): a vertical bar that fills smoothly, faint ticks where the
## Good and Perfect zones begin, a glow in the Good zone, a stronger glow in the Perfect zone and the combat fire
## from [member RhythmBalance.fire_threshold] up. Glow and fire are the shared juice pieces (core/ui/juice), with
## the same looks as the combat sequence column. Purely a view: call [method setup] then [method set_level].

enum Tier { NONE, GOOD, PERFECT, FIRE }

@export_group("Look")
## Fill colour below the Good zone, in the Good zone and in the Perfect zone.
@export var dough_color: Color = Color(0.96, 0.87, 0.68)
@export var good_color: Color = Color(1.0, 0.76, 0.32)
@export var perfect_color: Color = Color(1.0, 0.52, 0.2)
@export var tick_color: Color = Color(1.0, 0.95, 0.85, 0.45)
## Same colours and strengths as the combat SequenceJuice glow / fire tiers.
@export var glow_color: Color = Color(1.0, 0.82, 0.4)
@export var fire_glow_color: Color = Color(1.0, 0.5, 0.15)
@export_range(0.0, 3.0) var glow_intensity: float = 0.9
## Seconds the fill takes to reach a new level.
@export_range(0.0, 2.0) var fill_sec: float = 0.25
## Pixels between the frame and the fill.
@export var inset: float = 8.0

@onready var _frame: Panel = %Frame
@onready var _fill: Panel = %Fill
@onready var _good_tick: ColorRect = %GoodTick
@onready var _perfect_tick: ColorRect = %PerfectTick
@onready var _good_mark: Label = %GoodMark
@onready var _perfect_mark: Label = %PerfectMark
@onready var _percent: Label = %Percent
@onready var _glow: GlowFx = %Glow
@onready var _fire: FireFx = %Fire

var tier: Tier = Tier.NONE
var _good: float = 0.5
var _perfect: float = 0.7
var _fire_at: float = 0.85
var _level: float = 0.0
var _shown: float = 0.0
var _tween: Tween
var _fill_style: StyleBoxFlat


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fill_style = (_fill.get_theme_stylebox(&"panel") as StyleBoxFlat).duplicate()
	_fill.add_theme_stylebox_override(&"panel", _fill_style)
	resized.connect(_layout)
	_layout()
	_apply_tier()


func setup(balance: RhythmBalance) -> void:
	_good = balance.good_threshold
	_perfect = balance.perfect_threshold
	_fire_at = balance.fire_threshold
	if is_node_ready():
		_layout()
		_apply_tier()


## Target level 0..1; the fill tweens to it unless [param animate] is false.
func set_level(level: float, animate: bool = true) -> void:
	_level = clampf(level, 0.0, 1.0)
	if _tween != null:
		_tween.kill()
	if not animate or fill_sec <= 0.0 or not is_inside_tree():
		_set_shown(_level)
		return
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_set_shown, _shown, _level, fill_sec)


func get_level() -> float:
	return _level


## The level the bar currently shows (lags [method get_level] while it tweens).
func shown_level() -> float:
	return _shown


func is_glowing() -> bool:
	return _glow.visible


func is_burning() -> bool:
	return _fire.emitting


func tier_for(level: float) -> Tier:
	var eps: float = ShiftGrading.EPSILON
	if level + eps >= _fire_at:
		return Tier.FIRE
	if level + eps >= _perfect:
		return Tier.PERFECT
	if level + eps >= _good:
		return Tier.GOOD
	return Tier.NONE


func _set_shown(value: float) -> void:
	_shown = value
	_layout()
	var next: Tier = tier_for(_shown)
	if next != tier:
		tier = next
		_apply_tier()


func _bar_rect() -> Rect2:
	return Rect2(_frame.position, _frame.size)


func _layout() -> void:
	if not is_node_ready():
		return
	var bar: Rect2 = _bar_rect()
	var inner := Rect2(bar.position + Vector2(inset, inset), bar.size - Vector2(inset, inset) * 2.0)
	var fill_h: float = inner.size.y * _shown
	_fill.position = Vector2(inner.position.x, inner.end.y - fill_h)
	_fill.size = Vector2(inner.size.x, fill_h)
	_fill.visible = fill_h > 1.0
	var color: Color = dough_color
	if _shown >= _perfect:
		color = good_color.lerp(perfect_color, clampf((_shown - _perfect) / maxf(0.01, 1.0 - _perfect), 0.0, 1.0))
	elif _shown >= _good:
		color = good_color
	_fill_style.bg_color = color
	for pair: Array in [[_good_tick, _good_mark, _good], [_perfect_tick, _perfect_mark, _perfect]]:
		var tick: ColorRect = pair[0]
		var mark: Label = pair[1]
		var y: float = inner.end.y - inner.size.y * float(pair[2])
		tick.color = tick_color
		tick.position = Vector2(bar.position.x - 6.0, y - 1.5)
		tick.size = Vector2(bar.size.x + 12.0, 3.0)
		mark.position = Vector2(bar.position.x - mark.size.x - 12.0, y - mark.size.y * 0.5)
	_percent.text = "%d%%" % roundi(_shown * 100.0)
	_glow.fit_around(bar.size, bar.position)
	_fire.position = Vector2.ZERO
	_fire.emit_around(Rect2(inner.position.x, inner.end.y - fill_h, inner.size.x, fill_h), 12.0, false, true)


func _apply_tier() -> void:
	if not is_node_ready():
		return
	_glow.visible = tier != Tier.NONE
	match tier:
		Tier.GOOD:
			_glow.set_look(glow_color, glow_intensity, 5.0)
		Tier.PERFECT:
			_glow.set_look(glow_color, glow_intensity * 1.35, 7.0)
		Tier.FIRE:
			_glow.set_look(fire_glow_color, glow_intensity * 1.7, 9.0)
	_fire.emitting = tier == Tier.FIRE
