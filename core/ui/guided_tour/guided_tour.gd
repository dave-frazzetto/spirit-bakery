class_name GuidedTour
extends Control
## A guided tour over any screen (Night Shift SDD 15): dims the screen around one highlighted area per step and shows
## the speaker's line in a box styled like the dialogue box. A click or ui_accept advances, Skip (or Esc) ends it;
## finishing or skipping sets the story flag given to [method play]. While it runs it covers the whole screen, so what
## is underneath ignores the mouse; the host stops its own keyboard input while [method is_running].
##
## The host says where things are: [method play] takes a Callable giving the screen rectangle of a step's area. It is
## read every frame, so the highlight follows a thing that moves. Used by the bakery (the spell book's recipe tour, Go
## to sleep) and the shop front (opening, serving, Go to sleep).

## Emitted when the tour ends (finished or skipped).
signal ended(skipped: bool)
## The highlighted area of a [member TourStep.press_target] step was clicked: the tour has just ended, the host does
## what that area does.
signal target_pressed(area: StringName)

## Colour of the dimmed part of the screen.
@export var dim_color: Color = Color(0.03, 0.02, 0.06, 0.72):
	set(value):
		dim_color = value
		if is_node_ready():
			for rect: ColorRect in _dims():
				rect.color = dim_color
## Space left around the highlighted area, in pixels.
@export_range(0.0, 64.0, 1.0) var highlight_padding: float = 14.0
## Gap between the speech box and the screen edge.
@export_range(0.0, 200.0, 1.0) var box_margin: float = 24.0
## Widest the speech box gets (like the dialogue text box).
@export var max_box_width: float = 1400.0
## Narrowest speech box allowed beside a tall target.
@export var min_side_box_width: float = 620.0
## Seconds the speech box takes to fade in on each step.
@export_range(0.0, 1.0, 0.01) var step_fade_time: float = 0.18

var _tour: TourSteps = null
## area (StringName) -> its global screen Rect2 (no area = nothing highlighted).
var _area_rect: Callable = Callable()
## Story flag set when the running tour ends.
var _seen_flag: StringName = &""
## The highlighted rectangle now, in local space.
var _target: Rect2 = Rect2()
var _laid_out_for: Vector2 = Vector2.ZERO
var _index: int = -1
var _fade: Tween = null
## Horizontal space the box's stylebox takes around the line.
var _box_padding: float = 0.0

@onready var _dim_top: ColorRect = %DimTop
@onready var _dim_bottom: ColorRect = %DimBottom
@onready var _dim_left: ColorRect = %DimLeft
@onready var _dim_right: ColorRect = %DimRight
@onready var _frame: Control = %Frame
@onready var _box: Control = %SpeechBox
@onready var _name_label: Label = %SpeakerName
@onready var _line_label: Label = %LineLabel
@onready var _step_label: Label = %StepLabel
@onready var _skip_button: Button = %SkipButton


func _ready() -> void:
	hide()
	for rect: ColorRect in _dims():
		rect.color = dim_color
	_box_padding = _box.custom_minimum_size.x - _line_label.custom_minimum_size.x
	_skip_button.pressed.connect(skip)
	gui_input.connect(_on_gui_input)


## Starts [param tour]. [param area_rect] (StringName -> Rect2) gives each area's global screen rectangle;
## [param seen_flag] is the story flag set when the tour is finished or skipped. False when there is nothing to show.
func play(tour: TourSteps, area_rect: Callable, seen_flag: StringName) -> bool:
	if tour == null or tour.steps.is_empty() or is_running():
		return false
	_tour = tour
	_area_rect = area_rect
	_seen_flag = seen_flag
	_index = -1
	# One step has nothing to count or skip.
	_step_label.visible = tour.steps.size() > 1
	_skip_button.visible = tour.steps.size() > 1
	show()
	advance()
	return true


func is_running() -> bool:
	return visible and _index >= 0


func current_step() -> int:
	return _index


## Goes to the next step, or ends the tour after the last one.
func advance() -> void:
	_index += 1
	if _index >= _tour.steps.size():
		_end(false)
		return
	_show_step(_tour.steps[_index])


func skip() -> void:
	if visible:
		_end(true)


func _end(skipped: bool) -> void:
	hide()
	_index = -1
	_area_rect = Callable()
	if _seen_flag != &"":
		GameState.set_flag(_seen_flag)
	ended.emit(skipped)


func _process(_delta: float) -> void:
	if not is_running():
		return
	# The thing may move (a bubble popping in, the camera settling) and the window may change.
	var target: Rect2 = _find_target()
	if not target.is_equal_approx(_target) or size != _laid_out_for:
		_lay_out(target)


func _show_step(step: TourStep) -> void:
	_name_label.text = step.speaker
	_line_label.text = step.get_line()
	_step_label.text = "%d / %d" % [_index + 1, _tour.steps.size()]
	_lay_out(_find_target())
	# Wrapped label heights settle after one layout pass: place again then.
	_replace_box_later.call_deferred(_index)
	if _fade != null and _fade.is_valid():
		_fade.kill()
	_box.modulate.a = 0.0
	_fade = create_tween()
	_fade.tween_property(_box, "modulate:a", 1.0, maxf(step_fade_time, 0.01))


## The current step's area in local space, padded and kept on screen; the empty middle of the screen for none.
func _find_target() -> Rect2:
	var target: Rect2 = Rect2()
	if _area_rect.is_valid():
		target = _area_rect.call(_tour.steps[_index].area)
	if target.has_area():
		target.position -= global_position
		target = target.grow(highlight_padding).intersection(Rect2(Vector2.ZERO, size))
	return target if target.has_area() else Rect2(size * 0.5, Vector2.ZERO)


func _lay_out(target: Rect2) -> void:
	_target = target
	_laid_out_for = size
	_place_dims(target, size)
	_frame.visible = target.has_area()
	_frame.position = target.position
	_frame.size = target.size
	_place_box(target, size)


func _replace_box_later(step_index: int) -> void:
	await get_tree().process_frame
	if is_running() and _index == step_index:
		_place_box(_target, size)


func _place_dims(hole: Rect2, screen: Vector2) -> void:
	_set_rect(_dim_top, Rect2(0.0, 0.0, screen.x, hole.position.y))
	_set_rect(_dim_bottom, Rect2(0.0, hole.end.y, screen.x, screen.y - hole.end.y))
	_set_rect(_dim_left, Rect2(0.0, hole.position.y, hole.position.x, hole.size.y))
	_set_rect(_dim_right, Rect2(hole.end.x, hole.position.y, screen.x - hole.end.x, hole.size.y))


## Puts the speech box next to the target without covering it: below, above,
## or (for a tall target) beside it, in that order of preference.
func _place_box(target: Rect2, screen: Vector2) -> void:
	var full_width: float = minf(max_box_width, screen.x - box_margin * 2.0)
	var box_size: Vector2 = _fit_box(full_width)
	var room_below: float = screen.y - target.end.y - box_margin * 2.0
	var room_above: float = target.position.y - box_margin * 2.0
	if room_below >= box_size.y:
		_box.position = Vector2((screen.x - box_size.x) * 0.5, target.end.y + box_margin)
		return
	if room_above >= box_size.y:
		_box.position = Vector2((screen.x - box_size.x) * 0.5, target.position.y - box_margin - box_size.y)
		return
	var room_right: float = screen.x - target.end.x - box_margin * 2.0
	var room_left: float = target.position.x - box_margin * 2.0
	var side_room: float = maxf(room_right, room_left)
	if side_room >= min_side_box_width:
		box_size = _fit_box(minf(side_room, full_width))
		var x: float = target.end.x + box_margin if room_right >= room_left else target.position.x - box_margin - box_size.x
		var y: float = clampf(target.get_center().y - box_size.y * 0.5, box_margin, screen.y - box_size.y - box_margin)
		_box.position = Vector2(x, y)
		return
	_box.position = Vector2((screen.x - box_size.x) * 0.5, screen.y - box_size.y - box_margin)


## Sizes the speech box to [param width] and returns its size.
func _fit_box(width: float) -> Vector2:
	var text_width: float = maxf(width - _box_padding, 100.0)
	# Measure the wrapped line now: a Label only re-wraps after the next layout pass.
	var font: Font = _line_label.get_theme_font(&"font")
	var font_size: int = _line_label.get_theme_font_size(&"font_size")
	var text_height: float = font.get_multiline_string_size(_line_label.text, HORIZONTAL_ALIGNMENT_LEFT, text_width, font_size).y
	_line_label.custom_minimum_size = Vector2(text_width, ceilf(text_height) + 4.0)
	_box.custom_minimum_size.x = width
	_box.size = Vector2(width, 0.0)
	_box.reset_size()
	return _box.size


func _set_rect(control: Control, rect: Rect2) -> void:
	control.position = rect.position
	control.size = Vector2(maxf(rect.size.x, 0.0), maxf(rect.size.y, 0.0))


func _dims() -> Array[ColorRect]:
	return [_dim_top, _dim_bottom, _dim_left, _dim_right]


func _on_gui_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		var step: TourStep = _tour.steps[_index] if is_running() else null
		if step != null and step.press_target and _target.has_point(click.position):
			_end(false)
			target_pressed.emit(step.area)
			return
		advance()


func _input(event: InputEvent) -> void:
	if is_running() and event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		advance()
	elif is_running() and event.is_action_pressed(&"ui_cancel"):
		# Esc skips the tour (and never reaches the book under it, which would close).
		get_viewport().set_input_as_handled()
		skip()
