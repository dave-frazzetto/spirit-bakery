extends GutTest
## FightFormation: the fight row is ordered (Obi, witch | enemies front to back), evenly spaced for any
## group size the encounters use, moves to open floor away from walls, and asks to spread when badges
## would overlap. Numbers are in-test fixtures; the group size comes from the data.

const ENCOUNTER_DIR := "res://data/encounters/"


func _largest_group() -> int:
	var largest: int = 1
	for file: String in ResourceLoader.list_directory(ENCOUNTER_DIR):
		var encounter := load(ENCOUNTER_DIR + file) as EncounterData
		if encounter != null:
			largest = maxi(largest, encounter.enemies.size())
	return largest


func test_the_row_is_ordered_and_evenly_spaced_for_every_group_size() -> void:
	for count: int in range(1, _largest_group() + 1):
		var x: Array[float] = FightFormation.slot_offsets(count, 1.5, 2.0, 3.0)
		assert_eq(x.size(), FightFormation.FIRST_ENEMY_INDEX + count)
		assert_almost_eq(x[FightFormation.WITCH_INDEX] - x[FightFormation.OBI_INDEX], 1.5, 0.001, "Obi behind the witch")
		assert_almost_eq(x[FightFormation.FIRST_ENEMY_INDEX] - x[FightFormation.WITCH_INDEX], 3.0, 0.001, "gap to the front enemy")
		for i: int in range(FightFormation.FIRST_ENEMY_INDEX + 1, x.size()):
			assert_almost_eq(x[i] - x[i - 1], 2.0, 0.001, "enemies left to right, front to back")
		assert_almost_eq(x.min() + x.max(), 0.0, 0.001, "centred on the anchor")


func test_the_anchor_moves_off_a_wall_onto_open_floor() -> void:
	var floor_rects: Array[Rect2] = [Rect2(-10, -5, 20, 10)]
	var wall: Array[Rect2] = [Rect2(-10, -5, 20, 0.5)]   # along the north edge
	var area: Rect2 = FightFormation.footprint(FightFormation.slot_offsets(3, 1.5, 2.0, 3.0), 0.6, 1.0)
	var preferred := Vector2(0, -4.5)                    # touched right at the wall
	assert_false(FightFormation.is_clear(Rect2(area.position + preferred, area.size), floor_rects, wall))
	var anchor: Vector2 = FightFormation.choose_anchor(preferred, area, floor_rects, wall, 10.0, 0.5)
	assert_ne(anchor, Vector2.INF)
	assert_true(FightFormation.is_clear(Rect2(area.position + anchor, area.size), floor_rects, wall))
	assert_almost_eq(anchor.x, 0.0, 0.001, "moves the shortest way")
	assert_gt(anchor.y, preferred.y, "away from the wall")


func test_no_anchor_when_the_row_fits_nowhere() -> void:
	var corridor: Array[Rect2] = [Rect2(-10, -1, 20, 2)]
	var area: Rect2 = FightFormation.footprint(FightFormation.slot_offsets(1, 1.5, 2.0, 3.0), 0.6, 1.0)
	var none: Array[Rect2] = []
	assert_eq(FightFormation.choose_anchor(Vector2.ZERO, area, corridor, none, 5.0, 0.5), Vector2.INF)


func test_spread_factor_keeps_badges_apart() -> void:
	assert_eq(FightFormation.spread_factor([100.0, 400.0, 700.0], 216.0), 1.0, "already apart")
	assert_eq(FightFormation.spread_factor([500.0], 216.0), 1.0, "one badge")
	var f: float = FightFormation.spread_factor([300.0, 100.0, 200.0], 216.0)
	assert_almost_eq(f, 2.16, 0.001, "smallest gap 100 px must grow to 216")


func test_the_anchor_is_never_across_a_wall_from_the_witch() -> void:
	# Two rooms side by side (z < 0 and z > 0) split by a thin wall along z = 0; the witch is in the north one.
	var floor_rects: Array[Rect2] = [Rect2(-10, -6, 20, 12)]
	var wall: Array[Rect2] = [Rect2(-10, -0.25, 20, 0.5)]
	var area: Rect2 = FightFormation.footprint(FightFormation.slot_offsets(1, 1.5, 2.0, 3.0), 0.6, 0.3)
	var witch := Vector2(0, -1.0)
	var preferred := Vector2(0, 1.5)    # the group's midpoint is on the far side
	var anywhere: Vector2 = FightFormation.choose_anchor(preferred, area, floor_rects, wall, 10.0, 0.5)
	assert_gt(anywhere.y, 0.0, "without the glide check the far side wins")
	var reachable: Vector2 = FightFormation.choose_anchor(preferred, area, floor_rects, wall, 10.0, 0.5,
			witch, Vector2.ZERO, wall)
	assert_ne(reachable, Vector2.INF)
	assert_lt(reachable.y, 0.0, "stays on the witch's side")
	assert_true(FightFormation.is_path_clear(witch, reachable, wall))
	assert_false(FightFormation.is_path_clear(witch, anywhere, wall), "the far spot is behind the wall")
