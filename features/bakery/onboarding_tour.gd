class_name OnboardingTour
extends Control
## First-time guided tour of the planning screen (Night Shift SDD 15). Dims the
## screen around one highlighted area per step and shows the speaker's line in
## a box styled like the dialogue box. A click or ui_accept advances, Skip ends
## it; finishing or skipping sets [constant SEEN_FLAG]. While it runs it covers
## the whole screen, so the panel underneath ignores input.
##
## It only READS from the panel ([method PlanningPanel.highlight_rect],
## [method PlanningPanel.has_addable_recipe]); remove it and planning still works.

## Emitted when the tour ends (finished or skipped).
signal ended(skipped: bool)

## Story flag set when the tour was finished or skipped.
const SEEN_FLAG := &"night_shift_tour_seen"

## The steps (area name + line), designer data.
@export var tour: TourSteps = preload("res://data/night_shift/tour_steps.tres")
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

var _source: PlanningPanel = null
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


## Starts the tour over [param panel] when it was never seen and something can be
## planned (SDD 16.2). Returns true when it started.
func maybe_start(panel: PlanningPanel) -> bool:
	if not BookTabs.tour_may_start() or panel == null or not panel.has_addable_recipe():
		return false
	if tour == null or tour.steps.is_empty():
		return false
	start(panel)
	return true


## Starts the tour over [param panel] unconditionally.
func start(panel: PlanningPanel) -> void:
	_source = panel
	_index = -1
	BookTabs.record_onboarding()
	show()
	advance()


func is_running() -> bool:
	return visible and _index >= 0


func current_step() -> int:
	return _index


## Goes to the next step, or ends the tour after the last one.
func advance() -> void:
	_index += 1
	if _index >= tour.steps.size():
		_end(false)
		return
	_show_step(tour.steps[_index])


func skip() -> void:
	if visible:
		_end(true)


func _end(skipped: bool) -> void:
	hide()
	_index = -1
	_source = null
	GameState.set_flag(SEEN_FLAG)
	ended.emit(skipped)


func _show_step(step: TourStep) -> void:
	var screen: Vector2 = size
	var target: Rect2 = Rect2()
	if _source != null and is_instance_valid(_source):
		target = _source.highlight_rect(step.area)
	if target.has_area():
		target = target.grow(highlight_padding).intersection(Rect2(Vector2.ZERO, screen))
		# Convert from global to this control's local space.
		target.position -= global_position
	else:
		target = Rect2(screen * 0.5, Vector2.ZERO)
	_place_dims(target, screen)
	_frame.visible = target.has_area()
	_frame.position = target.position
	_frame.size = target.size
	_name_label.text = step.speaker
	_line_label.text = step.get_line()
	_step_label.text = "%d / %d" % [_index + 1, tour.steps.size()]
	_place_box(target, screen)
	# Wrapped label heights settle after one layout pass: place again then.
	_replace_box_later.call_deferred(target, screen, _index)
	if _fade != null and _fade.is_valid():
		_fade.kill()
	_box.modulate.a = 0.0
	_fade = create_tween()
	_fade.tween_property(_box, "modulate:a", 1.0, maxf(step_fade_time, 0.01))


func _replace_box_later(target: Rect2, screen: Vector2, step_index: int) -> void:
	await get_tree().process_frame
	if is_running() and _index == step_index:
		_place_box(target, screen)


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
		advance()


func _input(event: InputEvent) -> void:
	if is_running() and event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		advance()
	elif is_running() and event.is_action_pressed(&"ui_cancel"):
		# Esc skips the tour (and never reaches the book under it, which would close).
		get_viewport().set_input_as_handled()
		skip()
