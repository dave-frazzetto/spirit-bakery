class_name StarButton
extends Control
## One star on a familiar's star chart ([StarChartView], PRD familiar-constellations): a small control centred on the
## star, so hit testing, the hover tooltip and focus work per star. Drawn in [method _draw] (placeholder art): a lit
## star is bright gold with a soft glow, a lightable one pulses gently, a blocked one is dim, a star of a hidden
## constellation is a faint blurred outline that takes no input. Presentation only: a click (a tap in touch mode, or
## ui_accept with focus) emits [signal pressed]; the chart decides what happens and calls [method flare] or
## [method shake].

## The player clicked or tapped the star.
signal pressed(star_id: StringName)

enum State {
	## Lit (rank 1 or more): bright gold, glowing; with [member spendable] it also pulses (one more rank can be spent).
	LIT,
	## Can be lit now: pulses.
	LIGHTABLE,
	## Revealed but not lightable now (a required star is unlit, or the Obols are short): dim.
	BLOCKED,
	## Its constellation is hidden: faint blurred outline, no input.
	HIDDEN,
}

## Where the name label sits around the star (the chart picks the side its lines leave free).
enum LabelSide {BELOW, LEFT, RIGHT, ABOVE}

@export_range(2.0, 30.0, 0.5) var core_radius: float = 13.0
@export var lit_color: Color = Color(1.0, 0.84, 0.4)
@export var lit_glow_color: Color = Color(1.0, 0.68, 0.22, 0.5)
@export var lightable_color: Color = Color(0.86, 0.9, 1.0)
@export var blocked_color: Color = Color(0.55, 0.6, 0.78, 0.55)
@export var hidden_color: Color = Color(0.62, 0.66, 0.92, 0.1)
@export var focus_color: Color = Color(1.0, 0.9, 0.6, 0.7)
## Seconds of one breath of a lightable star's pulse.
@export_range(0.3, 5.0, 0.05) var pulse_seconds: float = 1.3
## How much bigger a star swells when it flares (lighting it).
@export_range(1.0, 3.0, 0.05) var flare_scale: float = 1.8
## Pixels between the star's centre and its name label.
@export_range(0.0, 80.0, 1.0) var label_gap: float = 24.0
## Pixels between the rank pips, their radius, and how far under the star's centre they sit.
@export_range(4.0, 30.0, 0.5) var pip_spacing: float = 13.0
@export_range(1.0, 10.0, 0.5) var pip_radius: float = 4.0
@export_range(10.0, 60.0, 1.0) var pip_drop: float = 25.0
@export var pip_empty_color: Color = Color(0.7, 0.75, 0.95, 0.5)
## Pixels a blocked star moves sideways when it shakes.
@export_range(0.0, 30.0, 0.5) var shake_pixels: float = 6.0

var star: StarData = null
var state: State = State.BLOCKED
var label_side: LabelSide = LabelSide.BELOW
## Spent stars on it (0..max_rank): drawn as filled pips of the star's max_rank.
var rank: int = 0
## Whether one more star can be spent on it right now (a lit star pulses, a dark one is lightable).
var spendable: bool = false
## 0..1, the lightable star's breath (driven by a looping tween).
var pulse: float = 0.0:
	set(value):
		pulse = value
		queue_redraw()
## 0..1, the burst of light when the star is lit (tweened back to 0).
var flare_amount: float = 0.0:
	set(value):
		flare_amount = value
		queue_redraw()
## Size multiplier of the drawn star (the flare swells it; the name label keeps its size).
var swell: float = 1.0:
	set(value):
		swell = value
		queue_redraw()

var _hovered: bool = false
## Where the chart placed the star (the shake returns here).
var _home: Vector2 = Vector2.ZERO
var _pulse_tween: Tween = null
var _flare_tween: Tween = null
var _shake_tween: Tween = null
var _gesture: TouchGesture = TouchGesture.new()

@onready var _name_label: Label = %NameLabel


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_entered.connect(_set_hovered.bind(true))
	mouse_exited.connect(_set_hovered.bind(false))
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	_apply_state()
	_place_label()


## Shows [param p_star] in [param p_state] with [param tip] as its tooltip, [param p_rank] pips filled and
## [param p_spendable]: one more star can go on it.
func setup(p_star: StarData, p_state: State, tip: String, p_rank: int = 0, p_spendable: bool = false) -> void:
	star = p_star
	rank = p_rank
	spendable = p_spendable
	tooltip_text = tip
	state = p_state
	if is_node_ready():
		_apply_state()
		_place_label()
	queue_redraw()


func set_state(p_state: State) -> void:
	var changed: bool = p_state != state
	state = p_state
	if is_node_ready() and (changed or _name_label.text.is_empty()):
		_apply_state()
	queue_redraw()


## Puts the name label on [param side] of the star.
func set_label_side(side: LabelSide) -> void:
	label_side = side
	if is_node_ready():
		_place_label()


## Places the star's centre at [param centre] (parent coordinates).
func place(centre: Vector2) -> void:
	_home = centre - size * 0.5
	if _shake_tween == null or not _shake_tween.is_running():
		position = _home


## The star's centre in its parent's coordinates.
func centre() -> Vector2:
	return _home + size * 0.5


## Lighting it: the star swells and bursts with light, then settles.
func flare() -> void:
	if _flare_tween != null:
		_flare_tween.kill()
	swell = 1.0
	flare_amount = 1.0
	_flare_tween = create_tween().set_parallel(true)
	_flare_tween.tween_property(self, "swell", flare_scale, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_flare_tween.tween_property(self, "flare_amount", 0.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_flare_tween.chain().tween_property(self, "swell", 1.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Refused: a small sideways shake.
func shake() -> void:
	if _shake_tween != null:
		_shake_tween.kill()
	position = _home
	_shake_tween = create_tween()
	for offset: float in [shake_pixels, -shake_pixels, shake_pixels * 0.6, -shake_pixels * 0.4]:
		_shake_tween.tween_property(self, "position:x", _home.x + offset, 0.04)
	_shake_tween.tween_property(self, "position", _home, 0.05)


## Touch mode's hover: a long press shows the tooltip in a bubble (InputMode calls this).
func touch_long_pressed(at: Vector2) -> bool:
	if state == State.HIDDEN or tooltip_text.is_empty():
		return false
	_gesture.cancel()
	InputMode.show_tooltip(tooltip_text, at, self)
	return true


func _gui_input(event: InputEvent) -> void:
	if state == State.HIDDEN:
		return
	if event.is_action_pressed(&"ui_accept"):
		accept_event()
		_press()
		return
	var mb := event as InputEventMouseButton
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	if not InputMode.is_touch():
		if mb.pressed:
			release_focus.call_deferred()  # A click leaves no focus ring behind (keyboard focus keeps it).
			_press()
		return
	# Touch: a tap acts on release; a long press (the tooltip) or a drag is no tap.
	var now: float = Time.get_ticks_msec() / 1000.0
	if mb.pressed:
		_gesture.press(mb.position, now)
		return
	if not _gesture.is_down():
		return
	var kind: TouchGesture.Kind = _gesture.release(mb.position, now)
	if InputMode.gesture_consumed():
		return
	if kind == TouchGesture.Kind.TAP or kind == TouchGesture.Kind.DOUBLE_TAP:
		_press()


func _press() -> void:
	if star != null:
		pressed.emit(star.id)


## Anchors the name label at the star's centre and offsets it to [member label_side].
func _place_label() -> void:
	var width: float = 220.0
	var height: float = 30.0
	_name_label.set_anchors_preset(Control.PRESET_CENTER, false)
	_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var box: Rect2
	match label_side:
		LabelSide.LEFT:
			_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			box = Rect2(-label_gap - 4.0 - width, -height * 0.5, width, height)
		LabelSide.RIGHT:
			_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			box = Rect2(label_gap + 4.0, -height * 0.5, width, height)
		LabelSide.ABOVE:
			_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			box = Rect2(-width * 0.5, -label_gap + 6.0 - height, width, height)
		_:
			_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			box = Rect2(-width * 0.5, label_gap - 6.0 + _pip_extra(), width, height)
	_name_label.offset_left = box.position.x
	_name_label.offset_top = box.position.y
	_name_label.offset_right = box.end.x
	_name_label.offset_bottom = box.end.y


## Extra room under the star for the rank pips (a name label below sits under them).
func _pip_extra() -> float:
	return 12.0 if star != null and star.max_rank > 1 else 0.0


func _set_hovered(over: bool) -> void:
	_hovered = over
	queue_redraw()


func _apply_state() -> void:
	var hidden: bool = state == State.HIDDEN
	mouse_filter = Control.MOUSE_FILTER_IGNORE if hidden else Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE if hidden else Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _is_spendable() else Control.CURSOR_ARROW
	_name_label.text = star.display_name if star != null and not hidden else ""
	_name_label.modulate = Color(1, 1, 1, 1.0 if state == State.LIT else (0.9 if state == State.LIGHTABLE else 0.55))
	if _pulse_tween != null:
		_pulse_tween.kill()
		_pulse_tween = null
	pulse = 0.0
	if _is_spendable():
		_pulse_tween = create_tween().set_loops()
		_pulse_tween.tween_property(self, "pulse", 1.0, pulse_seconds * 0.5) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_pulse_tween.tween_property(self, "pulse", 0.0, pulse_seconds * 0.5) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _is_spendable() -> bool:
	return state == State.LIGHTABLE or (state == State.LIT and spendable)


func _draw() -> void:
	var c: Vector2 = size * 0.5
	var r: float = core_radius * swell
	match state:
		State.HIDDEN:
			# A blurred smudge: stacked, very faint discs and a soft ring, no core.
			_draw_glow(c, r * 2.0, hidden_color, 6)
			for i: int in 3:
				var ring: Color = Color(hidden_color, hidden_color.a * (0.8 - i * 0.25))
				draw_arc(c, r * (0.9 + i * 0.22), 0.0, TAU, 28, ring, 4.0 + i * 3.0, true)
		State.LIT:
			_draw_glow(c, r * (2.6 + flare_amount * 2.4), lit_glow_color, 7)
			_draw_rays(c, r * (1.9 + flare_amount * 2.0), Color(lit_color, 0.7 + flare_amount * 0.3), 2.0)
			draw_circle(c, r * 1.05, lit_color)
			draw_circle(c, r * 0.5, Color(1.0, 0.98, 0.88))
			if flare_amount > 0.0:
				draw_arc(c, r * (1.5 + (1.0 - flare_amount) * 3.5), 0.0, TAU, 40, Color(lit_color, flare_amount * 0.8), 3.0, true)
			if spendable:
				draw_arc(c, r * (1.5 + pulse * 0.3), 0.0, TAU, 32, Color(lit_color, 0.25 + pulse * 0.45), 2.0, true)
		State.LIGHTABLE:
			_draw_glow(c, r * (1.6 + pulse * 1.0), Color(lightable_color, 0.1 + pulse * 0.18), 5)
			draw_arc(c, r * (1.35 + pulse * 0.35), 0.0, TAU, 32, Color(lit_color, 0.35 + pulse * 0.45), 2.0, true)
			_draw_rays(c, r * (1.3 + pulse * 0.4), Color(lightable_color, 0.35 + pulse * 0.35), 1.5)
			draw_circle(c, r * 0.8, lightable_color)
		_:
			_draw_glow(c, r * 1.5, Color(blocked_color, blocked_color.a * 0.25), 3)
			draw_circle(c, r * 0.55, blocked_color)
	_draw_pips(c)
	if state != State.HIDDEN and (_hovered or has_focus()):
		draw_arc(c, r * 2.1, 0.0, TAU, 36, focus_color, 2.0, true)


## A soft halo: [param steps] stacked translucent discs (a cheap blur that renders the same on the web).
func _draw_glow(c: Vector2, radius: float, color: Color, steps: int) -> void:
	for i: int in steps:
		var t: float = float(i + 1) / float(steps)
		draw_circle(c, radius * (1.0 - t * 0.75), Color(color, color.a * t * 0.5))


## A four-pointed twinkle.
func _draw_rays(c: Vector2, length: float, color: Color, width: float) -> void:
	draw_line(c - Vector2(length, 0.0), c + Vector2(length, 0.0), color, width, true)
	draw_line(c - Vector2(0.0, length), c + Vector2(0.0, length), color, width, true)


## One pip per rank of a star with several ranks, centred under it: filled gold for the ranks spent.
func _draw_pips(c: Vector2) -> void:
	if star == null or state == State.HIDDEN or star.max_rank < 2:
		return
	var first: float = -pip_spacing * float(star.max_rank - 1) * 0.5
	for i: int in star.max_rank:
		var at: Vector2 = c + Vector2(first + pip_spacing * float(i), pip_drop)
		if i < rank:
			draw_circle(at, pip_radius + 1.5, Color(lit_glow_color, 0.5))
			draw_circle(at, pip_radius, lit_color)
		else:
			draw_arc(at, pip_radius, 0.0, TAU, 16, pip_empty_color, 1.5, true)
