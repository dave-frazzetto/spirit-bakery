extends GutTest
## Rules of the platform's hard-stepped effects (ADR platform-effects-are-hard-stepped-pixel-strips).


func _strip(side: int, count: int) -> Texture2D:
	return ImageTexture.create_from_image(Image.create(side * count, side, false, Image.FORMAT_RGBA8))


func test_frames_are_squares_side_by_side() -> void:
	assert_eq(PixelStrip.frames(_strip(8, 5)), 5)
	assert_eq(PixelStrip.frames(_strip(7, 1)), 1)


func test_frame_at_covers_every_frame_and_stays_inside() -> void:
	assert_eq(PixelStrip.frame_at(0.0, 4), 0)
	assert_eq(PixelStrip.frame_at(0.5, 4), 2)
	assert_eq(PixelStrip.frame_at(1.0, 4), 3)
	assert_eq(PixelStrip.frame_at(-1.0, 4), 0)


func test_ring_frame_is_the_nearest_drawn_radius() -> void:
	# 64 px square, 8 frames: frame k is (k + 1) * 4 px wide from its middle.
	var ring: Texture2D = _strip(64, 8)
	assert_eq(PixelStrip.ring_frame(ring, 16.0 / PixelStrip.PIXELS_PER_METRE), 3)
	assert_eq(PixelStrip.ring_frame(ring, 0.0), 0, "never below the smallest")
	assert_eq(PixelStrip.ring_frame(ring, 99.0), 7, "never above the largest")


func test_alpha_fades_in_hard_steps() -> void:
	assert_eq(PixelStrip.alpha_step(0.0), 0.0)
	assert_eq(PixelStrip.alpha_step(1.0), 1.0)
	assert_almost_eq(PixelStrip.alpha_step(0.5), 2.0 / 3.0, 0.001)
