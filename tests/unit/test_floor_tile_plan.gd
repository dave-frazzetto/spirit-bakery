extends GutTest
## The drawn floor's node-free rules (FloorTilePlan) and FloorDressing's promise to leave the floor alone
## while nothing is drawn.


func _rects(list: Array) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	rects.assign(list)
	return rects


## Every run as "from>to@outward", sorted.
func _runs(floors: Array[Rect2]) -> Array[String]:
	var found: Array[String] = []
	for run: FloorTilePlan.EdgeRun in FloorTilePlan.edge_runs(floors):
		found.append(_run(run.from, run.to, run.outward))
	found.sort()
	return found


func _run(from: Vector2, to: Vector2, outward: Vector2) -> String:
	return "%.2f,%.2f>%.2f,%.2f@%d,%d" % [from.x, from.y, to.x, to.y, int(outward.x), int(outward.y)]


func _sorted(list: Array[String]) -> Array[String]:
	list.sort()
	return list


func _art(drawn: bool) -> SceneryArt:
	var art := SceneryArt.new()
	art.id = &"tile"
	if drawn:
		art.texture = ImageTexture.create_from_image(Image.create_empty(32, 32, false, Image.FORMAT_RGBA8))
	return art


func _patch() -> GroundPatch:
	var patch := GroundPatch.new()
	patch.size = Vector2(5.5, 4.0)
	patch.stone = true
	add_child_autofree(patch)
	return patch


func test_variant_is_stable_in_range_and_uses_every_tile() -> void:
	var seen: Dictionary[int, bool] = {}
	for y: int in range(-10, 10):
		for x: int in range(-10, 10):
			var cell := Vector2i(x, y)
			var pick: int = FloorTilePlan.variant(cell, 77, 3)
			assert_eq(FloorTilePlan.variant(cell, 77, 3), pick)
			assert_between(pick, 0, 2)
			seen[pick] = true
	assert_eq(seen.size(), 3)


func test_overlay_chance_bounds() -> void:
	for x: int in 50:
		var cell := Vector2i(x, -x)
		assert_eq(FloorTilePlan.overlay(cell, 5, 3, 0.0), -1)
		assert_between(FloorTilePlan.overlay(cell, 5, 3, 1.0), 0, 2)


func test_cells_of_overlapping_rects_are_listed_once() -> void:
	var cells: Array[Vector2i] = FloorTilePlan.cells(_rects([Rect2(0, 0, 2, 1), Rect2(1, 0, 1.5, 1)]))
	cells.sort()
	assert_eq(cells, [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)] as Array[Vector2i])


func test_one_rect_has_four_runs_facing_out() -> void:
	assert_eq(_runs(_rects([Rect2(0, 0, 4, 3)])), _sorted([
		_run(Vector2(0, 0), Vector2(4, 0), Vector2.UP), _run(Vector2(0, 3), Vector2(4, 3), Vector2.DOWN),
		_run(Vector2(0, 0), Vector2(0, 3), Vector2.LEFT), _run(Vector2(4, 0), Vector2(4, 3), Vector2.RIGHT),
	]))


func test_touching_rects_merge_into_one_outline() -> void:
	assert_eq(_runs(_rects([Rect2(0, 0, 2, 3), Rect2(2, 0, 2, 3)])), _runs(_rects([Rect2(0, 0, 4, 3)])))


func test_half_metre_corridor_splits_the_wider_edge() -> void:
	var runs: Array[String] = _runs(_rects([Rect2(0, 0, 9, 4), Rect2(1.75, 4, 5.5, 3)]))
	assert_eq(runs.size(), 8)
	assert_has(runs, _run(Vector2(0, 4), Vector2(1.75, 4), Vector2.DOWN))
	assert_has(runs, _run(Vector2(7.25, 4), Vector2(9, 4), Vector2.DOWN))
	assert_has(runs, _run(Vector2(1.75, 4), Vector2(1.75, 7), Vector2.LEFT))


func test_is_covered_needs_the_whole_square() -> void:
	var floors: Array[Rect2] = _rects([Rect2(0, 0, 2.5, 1), Rect2(2.5, 0, 2, 1)])
	assert_true(FloorTilePlan.is_covered(Vector2i(0, 0), floors))
	assert_true(FloorTilePlan.is_covered(Vector2i(2, 0), floors), "two rects together")
	assert_false(FloorTilePlan.is_covered(Vector2i(4, 0), floors), "half off the floor")
	assert_false(FloorTilePlan.is_covered(Vector2i(0, 1), floors))


func test_a_set_without_drawings_touches_nothing() -> void:
	var tiles := FloorTileSet.new()
	tiles.groups = [_group([_art(false), null])]
	tiles.patch_a = [_art(true)]
	tiles.overlays = [_art(true)]
	var patch: GroundPatch = _patch()
	var before: Material = patch.material_override
	var dressing := FloorDressing.new()
	add_child_autofree(dressing)
	dressing.apply([patch], tiles, 3)
	assert_true(tiles.is_empty())
	assert_false(dressing.has_base())
	assert_same(patch.material_override, before)


func test_a_drawn_set_dresses_the_floor_and_clear_restores_it() -> void:
	var tiles := FloorTileSet.new()
	tiles.groups = [_group([_art(true), _art(true)])]
	tiles.patch_a = [_art(true)]
	tiles.patch_b = [_art(true)]
	tiles.overlays = [_art(true)]
	tiles.overlay_chance = 1.0
	tiles.shaft = _art(true)
	tiles.shaft_edge_left = _art(true)
	tiles.shaft_edge_right = _art(true)
	var patch: GroundPatch = _patch()
	var before: Material = patch.material_override
	var dressing := FloorDressing.new()
	add_child_autofree(dressing)
	dressing.apply([patch], tiles, 3, 0.5)
	assert_true(dressing.has_base())
	assert_same(patch.material_override, dressing.get_material())
	assert_eq(dressing.get_material().get_shader_parameter(&"brightness"), 0.5)
	assert_gt(int(dressing.get_material().get_shader_parameter(&"shaft_layer")), -1)
	dressing.clear()
	assert_false(dressing.has_base())
	assert_same(patch.material_override, before)


func test_overlays_never_touch_each_other() -> void:
	var taken: Array[Vector2i] = []
	for y: int in 12:
		for x: int in 12:
			if FloorTilePlan.lone_overlay(Vector2i(x, y), 9, 2, 0.4) >= 0:
				taken.append(Vector2i(x, y))
	assert_gt(taken.size(), 0)
	for cell: Vector2i in taken:
		for other: Vector2i in taken:
			var apart: Vector2i = (cell - other).abs()
			assert_true(cell == other or maxi(apart.x, apart.y) > 1, "%s and %s" % [cell, other])


func test_patches_are_the_same_for_a_seed_and_differ_by_kind() -> void:
	var floors: Array[Rect2] = _rects([Rect2(0, 0, 12, 10)])
	var first: Array[Vector4] = FloorTilePlan.patches(floors, 4, 0, 0.3, Vector2(1, 2))
	assert_gt(first.size(), 0)
	assert_eq(first, FloorTilePlan.patches(floors, 4, 0, 0.3, Vector2(1, 2)))
	assert_ne(first, FloorTilePlan.patches(floors, 4, 1, 0.3, Vector2(1, 2)))
	assert_ne(first, FloorTilePlan.patches(floors, 5, 0, 0.3, Vector2(1, 2)))
	assert_eq(FloorTilePlan.patches(floors, 4, 0, 0.0, Vector2(1, 2)).size(), 0)
	var blobs: Array[Vector4] = [Vector4(3, 3, 2, 1)]
	assert_gt(FloorTilePlan.patch_value(Vector2(3, 3), blobs, 0.5), 0.5)
	assert_almost_eq(FloorTilePlan.patch_value(Vector2(5, 3), blobs, 0.5), 0.5, 0.001)
	assert_lt(FloorTilePlan.patch_value(Vector2(9, 3), blobs, 0.5), 0.5)


func test_subset_is_distinct_sized_and_the_same_for_a_seed() -> void:
	for seed_value: int in 20:
		var picked: PackedInt32Array = FloorTilePlan.subset(8, 3, seed_value)
		assert_eq(picked.size(), 3)
		assert_eq(picked, FloorTilePlan.subset(8, 3, seed_value))
		for i: int in picked.size():
			assert_between(picked[i], 0, 7)
			assert_eq(picked.count(picked[i]), 1)
	assert_eq(FloorTilePlan.subset(2, 5, 1), PackedInt32Array([0, 1]))


func test_a_room_takes_its_tiles_from_one_group() -> void:
	var tiles := FloorTileSet.new()
	var cold: FloorTileGroup = _group([_art(true), _art(true), _art(true), _art(true)])
	var warm: FloorTileGroup = _group([_art(true), _art(true), _art(true), _art(true)])
	tiles.groups = [cold, warm, _group([_art(false)])]
	tiles.tiles_per_room = 3
	var taken: Dictionary[FloorTileGroup, bool] = {}
	for seed_value: int in 40:
		var base: Array[SceneryArt] = tiles.room_base(seed_value)
		assert_eq(base.size(), 3)
		var group: FloorTileGroup = cold if cold.tiles.has(base[0]) else warm
		taken[group] = true
		for art: SceneryArt in base:
			assert_true(group.tiles.has(art), "one group per room")
	assert_eq(taken.size(), 2, "both groups come up over many rooms")


func _group(pieces: Array) -> FloorTileGroup:
	var group := FloorTileGroup.new()
	group.tiles.assign(pieces)
	return group
