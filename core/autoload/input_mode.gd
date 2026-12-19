extends Node
## InputMode autoload: is the player on a touch screen (phone, tablet: mostly the web build) or on mouse and
## keyboard? Scenes keep their mouse and keyboard behaviour exactly as it is and add touch behaviour only while
## [method is_touch] is true (ADR `touch-mode-for-mobile-web`).
##
## Detection: a phone or tablet (web: the primary pointer is coarse; native: Android / iOS) starts in touch mode
## and stays there. A desktop starts in mouse mode; a real touch switches a touchscreen laptop to touch mode and
## the next real mouse move switches it back. Overrides for testing: command line [code]-- --touch[/code] /
## [code]-- --no-touch[/code], or the web URL [code]?touch=1[/code] / [code]?touch=0[/code]; a forced touch mode on a
## desktop turns the mouse into a finger (Input.emulate_touch_from_mouse).
##
## Touch replaces hover with a long press: holding a finger still on a control calls its
## [code]touch_long_pressed(global_position) -> bool[/code] method if it has one (a [CardView] opens the
## [CardInspector]), else shows its tooltip text in a bubble. A long press never also counts as a tap
## ([method gesture_consumed]).

## The mode changed (touch true: show the touch controls).
signal mode_changed(touch: bool)

const INSPECTOR_SCENE: PackedScene = preload("res://core/ui/touch/card_inspector.tscn")
const TOOLTIP_SCENE: PackedScene = preload("res://core/ui/touch/touch_tooltip.tscn")
## Seconds after a touch during which mouse moves are taken for the browser's touch-to-mouse echoes.
const _MOUSE_ECHO_SEC := 1.0
## A touch press and its emulated mouse press arrive within this many seconds of each other.
const _PRESS_PAIR_SEC := 0.3

var settings: TouchSettings

var _touch: bool = false
## Forced by a command-line or URL override: never switches.
var _forced: bool = false
## The device's primary pointer is a finger: never switches back to mouse mode.
var _sticky: bool = false
var _gesture: TouchGesture
var _gesture_consumed: bool = false
## Frame in which a control used up the finger's press ([method consume_gesture]); -1 when none.
var _consumed_frame: int = -1
var _last_touch_sec: float = -INF
var _inspector: CardInspector
var _tooltip: TouchTooltip
var _tooltip_source: Control
## The bubble the latest press hid (source and text), so a tap on the same badge toggles it off
## ([method was_hidden_by_press]); cleared by a press that hid nothing and by a new bubble.
var _press_hidden_source: Control
var _press_hidden_text: String = ""
var _press_hidden_sec: float = -1.0
var _native_tooltip_delay: Variant


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	settings = TouchSettings.get_default()
	_gesture = TouchGesture.from_settings(settings)
	# A bubble must not outlive the moment it was about: a new scene, the game menu or the debug overlay.
	EventBus.scene_changed.connect(func(_id: StringName) -> void: hide_tooltip())
	EventBus.game_menu_opened.connect(hide_tooltip)
	EventBus.game_menu_closed.connect(func(_resumed: bool) -> void: hide_tooltip())
	var forced: int = _forced_mode()
	if forced >= 0:
		_forced = true
		_set_touch(forced == 1)
		if _touch and not DisplayServer.is_touchscreen_available():
			Input.emulate_touch_from_mouse = true
	elif _primary_pointer_is_finger():
		_sticky = true
		_set_touch(true)


## True while the touch controls are on.
func is_touch() -> bool:
	return _touch


## Turns touch mode on or off (tests and screenshots; overrides detection until the next real input switches it).
func set_touch(on: bool) -> void:
	_set_touch(on)


## True when the current (or last) finger's gesture is used up: its long press fired, or it began on the open card
## inspector (that tap only closes it). Its release must not also act as a tap. Reset by the next press.
func gesture_consumed() -> bool:
	return _gesture_consumed


## A control used up the current finger's press (for example closing an overlay): its release is no tap.
func consume_gesture() -> void:
	_gesture_consumed = true
	_consumed_frame = Engine.get_process_frames()


## Opens the full-screen card inspector on [param card] (closes on the next tap). [param live_info] (see
## [method CardView.live_info]) shows the card's live numbers and formula.
func inspect_card(card: CardData, live_info: Dictionary = {}) -> void:
	if card == null:
		return
	if _inspector == null or not is_instance_valid(_inspector):
		_inspector = INSPECTOR_SCENE.instantiate() as CardInspector
		add_child(_inspector)
	_inspector.open(card, settings, live_info)


## True while the card inspector covers the screen (scenes ignore taps meant for it).
func is_inspector_open() -> bool:
	return _inspector != null and is_instance_valid(_inspector) and _inspector.is_open()


func close_inspector() -> void:
	if is_inspector_open():
		_inspector.close()


## Shows [param text] in a bubble above [param at] (global pixels) until the next press.
## [param source] is the control that asked for it: the bubble goes when that control is hidden or freed.
func show_tooltip(text: String, at: Vector2, source: Control = null) -> void:
	if text.strip_edges().is_empty():
		return
	if _tooltip == null or not is_instance_valid(_tooltip):
		_tooltip = TOOLTIP_SCENE.instantiate() as TouchTooltip
		add_child(_tooltip)
	_tooltip.show_text(text, at, TextStyle.touch_px(TextStyle.Role.BODY))
	_tooltip_source = source
	_press_hidden_source = null
	_press_hidden_text = ""


## True when the latest press (the start of this tap) hid a bubble from [param source] with [param text]: the tap
## on the same badge closes it instead of showing it again.
func was_hidden_by_press(source: Control, text: String) -> bool:
	return source != null and _press_hidden_source == source and _press_hidden_text == text


## A press anywhere hides the bubble and remembers what it hid (the touch event and its emulated mouse press may
## both arrive, not always in the same frame: the second one within [constant _PRESS_PAIR_SEC] keeps the record).
func _hide_tooltip_on_press() -> void:
	if get_tooltip_text() != "":
		_press_hidden_source = _tooltip_source
		_press_hidden_text = get_tooltip_text()
		_press_hidden_sec = _now()
	elif _now() - _press_hidden_sec > _PRESS_PAIR_SEC:
		_press_hidden_source = null
		_press_hidden_text = ""
	hide_tooltip()


func get_tooltip_text() -> String:
	return _tooltip.get_text() if _tooltip != null and is_instance_valid(_tooltip) and _tooltip.visible else ""


func _notification(what: int) -> void:
	# The Android back button.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		hide_tooltip()


func _set_touch(on: bool) -> void:
	if on == _touch:
		return
	_touch = on
	_set_native_tooltips(not on)
	get_tree().root.scaling_3d_scale = settings.scaling_3d_scale if on else 1.0
	if not on:
		close_inspector()
		_hide_tooltip()
	mode_changed.emit(on)


## 1 = forced touch, 0 = forced mouse, -1 = detect.
func _forced_mode() -> int:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.has("--touch"):
		return 1
	if args.has("--no-touch"):
		return 0
	if OS.has_feature("web"):
		var value: Variant = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('touch')", true)
		if value is String:
			return 1 if value == "1" else (0 if value == "0" else -1)
	return -1


func _primary_pointer_is_finger() -> bool:
	if OS.has_feature("web"):
		return bool(JavaScriptBridge.eval("window.matchMedia('(pointer: coarse)').matches", true))
	return OS.has_feature("mobile")


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if (key != null and key.pressed) or event.is_action_pressed(&"ui_cancel"):
		hide_tooltip()
	var mouse_press := event as InputEventMouseButton
	if mouse_press != null and mouse_press.pressed and _touch:
		# Touch mode on the web or with --touch: the emulated mouse press of a tap also closes the bubble.
		_hide_tooltip_on_press()
	var touch_event := event as InputEventScreenTouch
	if touch_event != null:
		_last_touch_sec = _now()
		if not _forced and not _touch and touch_event.device != InputEvent.DEVICE_ID_EMULATION:
			_set_touch(true)
		if touch_event.index == 0:
			_feed_touch(touch_event)
		return
	var drag := event as InputEventScreenDrag
	if drag != null:
		_last_touch_sec = _now()
		if drag.index == 0 and _touch:
			_gesture.move(drag.position, _now())
		return
	var motion := event as InputEventMouseMotion
	if motion != null and _touch and not _forced and not _sticky and motion.device != InputEvent.DEVICE_ID_EMULATION \
			and _now() - _last_touch_sec > _MOUSE_ECHO_SEC and motion.relative.length() > 2.0:
		_set_touch(false)


func _feed_touch(event: InputEventScreenTouch) -> void:
	if not _touch:
		return
	if event.pressed:
		# The emulated mouse press can reach the controls before this touch event: a control that used the press up
		# in this frame (the inspector closing) consumed the gesture too.
		_gesture_consumed = is_inspector_open() or _consumed_frame == Engine.get_process_frames()
		_hide_tooltip_on_press()
		_gesture.press(event.position, _now())
	else:
		_gesture.release(event.position, _now())


func _process(_delta: float) -> void:
	if _tooltip_source != null and (not is_instance_valid(_tooltip_source) or not _tooltip_source.is_visible_in_tree()):
		hide_tooltip()
	if _touch and _gesture.is_down() and _gesture.update(_now()) == TouchGesture.Kind.LONG_PRESS:
		_gesture_consumed = true
		_dispatch_long_press(_gesture.get_start())


#region Long press
func _hide_tooltip() -> void:
	hide_tooltip()


## Hides the touch tooltip bubble (no-op when none is shown).
func hide_tooltip() -> void:
	_tooltip_source = null
	if _tooltip != null and is_instance_valid(_tooltip):
		_tooltip.visible = false


## A finger cannot dismiss Godot's native hover tooltips, so in touch mode they never open (a huge delay);
## the long-press bubble is the only tooltip there.
func _set_native_tooltips(on: bool) -> void:
	if _native_tooltip_delay == null:
		_native_tooltip_delay = ProjectSettings.get_setting("gui/timers/tooltip_delay_sec", 0.5)
	ProjectSettings.set_setting("gui/timers/tooltip_delay_sec", _native_tooltip_delay if on else 100000.0)


## Finds the control under [param at] and lets it (or the nearest ancestor that cares) handle the long press.
func _dispatch_long_press(at: Vector2) -> void:
	if is_inspector_open():
		return
	var node: Node = control_at(at)
	while node != null and node is CanvasItem:
		if node.has_method(&"touch_long_pressed") and bool(node.call(&"touch_long_pressed", at)):
			return
		var control := node as Control
		# Buttons explain themselves (and a release on them still presses them), so they get no bubble.
		if control != null and not control is BaseButton:
			var tip: String = control.get_tooltip(control.get_global_transform_with_canvas().affine_inverse() * at)
			if not tip.strip_edges().is_empty():
				show_tooltip(tip, at, control)
				return
		node = node.get_parent()


## The topmost visible control under [param at] (root viewport pixels) that takes the pointer (mouse filter not
## IGNORE): the one drawn on top, by canvas layer, then z index, then tree order. Null when none.
func control_at(at: Vector2) -> Control:
	var best: Array = [null, [-1000000, -1000000, -1]]  # control, [layer, z, draw order]
	var order: Array[int] = [0]
	_collect_hits(get_tree().root, at, 0, 0, best, order)
	return best[0] as Control


func _collect_hits(node: Node, at: Vector2, layer: int, z: int, best: Array, order: Array[int]) -> void:
	for child: Node in node.get_children():
		if child is Viewport:
			continue
		var child_layer: int = layer
		var child_z: int = z
		if child is CanvasLayer:
			if not (child as CanvasLayer).visible:
				continue
			child_layer = (child as CanvasLayer).layer
			child_z = 0
		elif child is CanvasItem:
			var item := child as CanvasItem
			if not item.visible:
				continue
			child_z = (z + item.z_index) if item.z_as_relative else item.z_index
		order[0] += 1
		var control := child as Control
		if control != null and control.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			var local: Vector2 = control.get_global_transform_with_canvas().affine_inverse() * at
			var key: Array = [child_layer, child_z, order[0]]
			if Rect2(Vector2.ZERO, control.size).has_point(local) and _key_above(key, best[1]):
				best[0] = control
				best[1] = key
		_collect_hits(child, at, child_layer, child_z, best, order)


func _key_above(a: Array, b: Array) -> bool:
	for i: int in a.size():
		if int(a[i]) != int(b[i]):
			return int(a[i]) > int(b[i])
	return false
#endregion
