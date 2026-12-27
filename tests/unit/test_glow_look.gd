extends GutTest
## The frames of a pulsing glow (GlowLook).


func test_pulse_goes_through_the_frames_and_back() -> void:
	var look := GlowLook.new()
	look.frames = 4
	look.seconds = 6.0
	var shown: Array[int] = []
	for second: int in 7:
		shown.append(look.pulse_frame(second + 0.5))
	assert_eq(shown, [0, 1, 2, 3, 2, 1, 0] as Array[int])


func test_a_single_frame_never_moves() -> void:
	var look := GlowLook.new()
	for time: float in [0.0, 0.4, 7.3]:
		assert_eq(look.pulse_frame(time), 0)
