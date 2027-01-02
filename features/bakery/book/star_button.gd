class_name StarButton
extends Control
## One star on a familiar's star chart ([StarChartView], PRD familiar-constellations): a small control centred on the
## star, so hit testing, the hover tooltip and focus work per star. Drawn in hard pixels ([PixelBatch]): a lit star is
## bright gold with rays, a lightable one pulses gently, a blocked one is dim, a star of a hidden constellation is a faint
## ring that takes no input. Presentation only: a click (a tap in touch mode, or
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
	## Its constellation is hidden: faint ring, no input.
	HIDDEN,
}

## Where the name label sits around the star (the chart picks the side its lines leave free).
enum LabelSide {BELOW, LEFT, RIGHT, ABOVE}

@export_range(2.0, 30.0, 0.5) var core_radius: float = 13.0
## Palette colours: a lit star, its edge and its middle; a star that can be lit; one that cannot; a hidden one; the focus ring.
@export var lit_colour: String = "Moonlight yellow base"
@export var lit_edge_colour: String = "Moonlight yellow shadow"
@export var lit_middle_colour: String = "Moonlight yellow light"
@export var lightable_colour: String = "Witch white base"
@export var blocked_colour: String = "Dungeon cold base"
@export var hidden_colour: String = "Dungeon cold shadow"
@export var focus_colour: String = "Bakery warm light"
## Seconds of one breath of a lightable star's pulse.
@export_range(0.3, 5.0, 0.05) var pulse_seconds: float = 1.3
## How much bigger a star swells when it flares (lighting it).
@export_range(1.0, 3.0, 0.05) var flare_scale: float = 1.8
## Pixels between the star's centre and its name label.
@export_range(0.0, 80.0, 1.0) var label_gap: float = 24.0
## Pixels between the rank pips, their radius, and how far under the star's centre they sit.
@export_range(4.0, 30.0, 0.5) var pip_spacing: float = 16.0
@export_range(1.0, 10.0, 0.5) var pip_radius: float = 6.0
@export_range(10.0, 60.0, 1.0) var pip_drop: float = 25.0
@export var pip_empty_colour: String = "Dungeon cold base"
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
		# In steps of one drawn pixel, so a star is drawn again only when it looks different.
		var step: float = snappedf(value, 0.25)
		if step != pulse:
			pulse = step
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
var _batch := PixelBatch.new()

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
	_home = ((centre - size * 0.5) / PixelBatch.PIXEL).round() * PixelBatch.PIXEL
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
	# The middle of a drawn pixel, so that the star is even on both sides.
	var c: Vector2 = size * 0.5 + Vector2.ONE * PixelBatch.PIXEL * 0.5
	var r: float = core_radius * swell
	var ring: float = PixelBatch.PIXEL
	match state:
		State.HIDDEN:
			_batch.add_ring(c, Vector2(r, r), ring, PixelBatch.colour(hidden_colour))
		State.LIT:
			_batch.add_disc(c, r * 2.0, PixelBatch.colour(lit_edge_colour, 0.25 + flare_amount * 0.25))
			_add_rays(c, r * (1.9 + flare_amount * 2.0), PixelBatch.colour(lit_colour))
			_batch.add_disc(c, r + ring, PixelBatch.colour(lit_edge_colour))
			_batch.add_disc(c, r, PixelBatch.colour(lit_colour))
			_batch.add_disc(c, r * 0.5, PixelBatch.colour(lit_middle_colour))
			if flare_amount > 0.0:
				var wave: float = r * (1.5 + (1.0 - flare_amount) * 3.5)
				_batch.add_ring(c, Vector2(wave, wave), ring, PixelBatch.colour(lit_colour))
			if spendable:
				_add_pulse(c, r)
		State.LIGHTABLE:
			_add_pulse(c, r)
			_add_rays(c, r * (1.3 + pulse * 0.4), PixelBatch.colour(lightable_colour))
			_batch.add_disc(c, r * 0.8, PixelBatch.colour(lightable_colour))
		_:
			_batch.add_disc(c, r * 0.7, PixelBatch.colour(blocked_colour))
	_add_pips(c)
	if state != State.HIDDEN and (_hovered or has_focus()):
		_batch.add_ring(c, Vector2(r, r) * 2.3, ring, PixelBatch.colour(focus_colour))
	_batch.draw_on(self)


## The ring that breathes round a star that can take one more.
func _add_pulse(c: Vector2, r: float) -> void:
	var wide: float = r + PixelBatch.PIXEL * (2.0 + roundf(pulse * 2.0))
	_batch.add_ring(c, Vector2(wide, wide), PixelBatch.PIXEL, PixelBatch.colour(lit_colour if pulse >= 0.5 else lit_edge_colour))


## A four-pointed twinkle.
func _add_rays(c: Vector2, length: float, color: Color) -> void:
	var half: float = PixelBatch.PIXEL * 0.5
	_batch.add_rect(Rect2(c - Vector2(length, half), Vector2(length, half) * 2.0), color)
	_batch.add_rect(Rect2(c - Vector2(half, length), Vector2(half, length) * 2.0), color)


## One pip per rank of a star with several ranks, centred under it: filled gold for the ranks spent.
func _add_pips(c: Vector2) -> void:
	if star == null or state == State.HIDDEN or star.max_rank < 2:
		return
	var first: float = -pip_spacing * float(star.max_rank - 1) * 0.5
	for i: int in star.max_rank:
		var at: Vector2 = c + Vector2(first + pip_spacing * float(i), pip_drop)
		var box := Rect2(at - Vector2.ONE * pip_radius, Vector2.ONE * pip_radius * 2.0)
		if i < rank:
			_batch.add_rect(box, PixelBatch.colour(lit_colour))
		else:
			_batch.add_frame(box, PixelBatch.colour(pip_empty_colour))
