extends GutTest
## Shapes in hard pixels ([PixelBatch]): every corner lies on the pixel grid, whatever was asked for.


func test_every_shape_lies_on_the_grid() -> void:
	var shapes: Dictionary[String, Callable] = {
		"rect": func(b: PixelBatch) -> void: b.add_rect(Rect2(1.3, 2.7, 17.1, 9.9), Color.WHITE),
		"frame": func(b: PixelBatch) -> void: b.add_frame(Rect2(1.3, 2.7, 27.1, 29.9), Color.WHITE),
		"disc": func(b: PixelBatch) -> void: b.add_disc(Vector2(20.5, 19.0), 13.3, Color.WHITE),
		"ring": func(b: PixelBatch) -> void: b.add_ring(Vector2(20.5, 19.0), Vector2(30, 14), 4.0, Color.WHITE),
		"pie": func(b: PixelBatch) -> void: b.add_pie(Vector2(18, 18), 18.0, -PI * 0.5, 1.0, Color.WHITE),
		"polygon": func(b: PixelBatch) -> void: b.add_polygon(PackedVector2Array([Vector2(1, 1), Vector2(40, 6), Vector2(13, 33)]), Color.WHITE),
		"line": func(b: PixelBatch) -> void: b.add_line(Vector2(50, 3), Vector2(7, 31), Color.WHITE, 2, 3),
	}
	for shape: String in shapes:
		var batch := PixelBatch.new()
		shapes[shape].call(batch)
		assert_false(batch.is_empty(), shape)
		for point: Vector2 in batch.points():
			if point != (point / PixelBatch.PIXEL).round() * PixelBatch.PIXEL:
				fail_test("%s: %s is between two pixels" % [shape, point])


func test_a_small_disc_is_the_same_on_all_sides() -> void:
	for at: Vector2 in [Vector2(40, 40), Vector2(42, 42), Vector2(41.2, 38.9)]:
		var batch := PixelBatch.new()
		batch.add_disc(at, 10.3, Color.WHITE)
		for point: Vector2 in batch.points():
			assert_true(batch.points().has(at.snapped(Vector2(2, 2)) * 2.0 - point), "%s has no opposite" % point)
		assert_gt(_area(batch), 300.0, "solid, no hole in the middle")


func test_areas_add_up() -> void:
	var half := PixelBatch.new()
	half.add_pie(Vector2(40, 40), 40.0, 0.0, PI, Color.WHITE)
	var whole := PixelBatch.new()
	whole.add_disc(Vector2(40, 40), 40.0, Color.WHITE)
	assert_almost_eq(_area(whole), PI * 40.0 * 40.0, 100.0)
	assert_almost_eq(_area(half) * 2.0, _area(whole), 1.0)
	var line := PixelBatch.new()
	line.add_line(Vector2(0, 2), Vector2(36, 2), Color.WHITE)
	assert_eq(_area(line), 160.0, "ten pixels, both ends drawn")


func test_stamping_fills_the_pixels_a_draw_would() -> void:
	var batch := PixelBatch.new()
	batch.add_disc(Vector2(40, 40), 30.0, Color.WHITE)
	batch.add_line(Vector2(4, 70), Vector2(77, 9), Color.WHITE, 3)
	var expected: Dictionary[Vector2i, bool] = {}
	var points: PackedVector2Array = batch.points()
	for i: int in range(0, points.size(), 6):
		for x: int in range(roundi(points[i].x / PixelBatch.PIXEL), roundi(points[i + 2].x / PixelBatch.PIXEL)):
			for y: int in range(roundi(points[i].y / PixelBatch.PIXEL), roundi(points[i + 2].y / PixelBatch.PIXEL)):
				expected[Vector2i(x, y)] = true
	var image := Image.create_empty(24, 24, false, Image.FORMAT_RGBA8)
	batch.stamp_on(image)
	assert_true(batch.is_empty(), "ready for the next piece")
	for x: int in 24:
		for y: int in 24:
			if (image.get_pixel(x, y).a > 0.0) != expected.has(Vector2i(x, y)):
				fail_test("pixel %d, %d differs" % [x, y])


func _area(batch: PixelBatch) -> float:
	var sum: float = 0.0
	var points: PackedVector2Array = batch.points()
	for i: int in range(0, points.size(), 3):
		sum += absf((points[i + 1] - points[i]).cross(points[i + 2] - points[i])) * 0.5
	return sum
