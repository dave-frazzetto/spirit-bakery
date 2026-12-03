extends GutTest
## TouchGesture: tap, double tap, long press and drag are told apart, and a drag or a long press never also ends
## in a tap. Timings come from the gesture's own fields, not from data/.

var _g: TouchGesture


func before_each() -> void:
	_g = TouchGesture.new()


func test_quick_still_release_is_a_tap() -> void:
	_g.press(Vector2(100, 100), 0.0)
	assert_eq(_g.release(Vector2(100 + _g.tap_slop * 0.5, 100), 0.1), TouchGesture.Kind.TAP)


func test_moving_past_the_slop_is_a_drag_and_not_a_tap() -> void:
	_g.press(Vector2(100, 100), 0.0)
	assert_eq(_g.move(Vector2(100 + _g.tap_slop + 1.0, 100), 0.05), TouchGesture.Kind.DRAG)
	assert_eq(_g.move(Vector2(300, 100), 0.06), TouchGesture.Kind.NONE, "a drag is reported once")
	assert_true(_g.is_dragging())
	assert_eq(_g.release(Vector2(100, 100), 0.1), TouchGesture.Kind.NONE, "coming back does not make it a tap")


func test_resting_finger_long_presses_once_and_its_release_is_no_tap() -> void:
	_g.press(Vector2(50, 50), 0.0)
	assert_eq(_g.update(_g.long_press_sec * 0.5), TouchGesture.Kind.NONE)
	assert_eq(_g.update(_g.long_press_sec), TouchGesture.Kind.LONG_PRESS)
	assert_eq(_g.update(_g.long_press_sec + 1.0), TouchGesture.Kind.NONE, "fires once")
	assert_true(_g.did_long_press())
	assert_eq(_g.release(Vector2(50, 50), _g.long_press_sec + 1.1), TouchGesture.Kind.NONE)


func test_a_drag_never_long_presses() -> void:
	_g.press(Vector2.ZERO, 0.0)
	_g.move(Vector2(_g.tap_slop * 2.0, 0), 0.05)
	assert_eq(_g.update(_g.long_press_sec * 2.0), TouchGesture.Kind.NONE)


func test_two_quick_taps_in_place_make_a_double_tap() -> void:
	_g.press(Vector2(10, 10), 0.0)
	assert_eq(_g.release(Vector2(10, 10), 0.05), TouchGesture.Kind.TAP)
	_g.press(Vector2(12, 10), 0.1)
	assert_eq(_g.release(Vector2(12, 10), 0.15), TouchGesture.Kind.DOUBLE_TAP)
	_g.press(Vector2(12, 10), 0.2)
	assert_eq(_g.release(Vector2(12, 10), 0.25), TouchGesture.Kind.TAP, "a third tap starts over")


func test_slow_or_distant_second_tap_is_a_plain_tap() -> void:
	_g.press(Vector2(10, 10), 0.0)
	_g.release(Vector2(10, 10), 0.05)
	_g.press(Vector2(10, 10), 0.05 + _g.double_tap_sec + 0.1)
	assert_eq(_g.release(Vector2(10, 10), 0.06 + _g.double_tap_sec + 0.1), TouchGesture.Kind.TAP, "too slow")
	_g.press(Vector2(10 + _g.tap_slop * 3.0, 10), 0.6)
	assert_eq(_g.release(Vector2(10 + _g.tap_slop * 3.0, 10), 0.62), TouchGesture.Kind.TAP, "too far")


func test_settings_feed_the_timings() -> void:
	var settings := TouchSettings.new()
	settings.long_press_sec = 0.9
	settings.tap_slop = 5.0
	settings.double_tap_sec = 0.2
	var g: TouchGesture = TouchGesture.from_settings(settings)
	assert_eq(g.long_press_sec, 0.9)
	assert_eq(g.tap_slop, 5.0)
	assert_eq(g.double_tap_sec, 0.2)
