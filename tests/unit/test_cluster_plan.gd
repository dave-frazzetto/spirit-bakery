extends GutTest
## The floor's clusters: the same room is dressed the same, in groups, on the floor and clear of what it must not cover.

var _floors: Array[Rect2] = [Rect2(0, 0, 8, 10), Rect2(8, 0, 6, 10)]
var _blocked: Array[Rect2] = [Rect2(3, 3, 2, 2)]
var _clear: Array[Vector3] = [Vector3(10, 5, 1.5)]


func _plan(seed_value: int) -> Array[ClusterPlan.Placement]:
	var rules := ClusterSet.new()
	rules.groups_per_10_square_metres = 1.5
	rules.group_size = Vector2i(2, 4)
	rules.stone_chance = 1.0
	return ClusterPlan.plan(_floors, _blocked, _clear, rules, 3, 2, seed_value)


func _places(placements: Array[ClusterPlan.Placement]) -> Array:
	return placements.map(func(p: ClusterPlan.Placement) -> Array: return [p.at, p.piece, p.stone])


func test_same_seed_gives_the_same_places() -> void:
	assert_eq(_places(_plan(5)), _places(_plan(5)))
	assert_ne(_places(_plan(5)), _places(_plan(6)))


func test_places_keep_to_the_floor_and_their_distances() -> void:
	var placements: Array[ClusterPlan.Placement] = _plan(5)
	assert_gt(placements.size(), 0)
	for p: ClusterPlan.Placement in placements:
		assert_true(_floors.any(func(rect: Rect2) -> bool: return rect.grow(-0.001).has_point(p.at)), "on the floor")
		assert_false(_blocked[0].has_point(p.at), "not in a wall")
		assert_gte(p.at.distance_to(Vector2(10, 5)), 1.5)


func test_they_stand_in_groups_with_one_stone_at_most() -> void:
	var sizes: Dictionary[int, int] = {}
	var stones: Dictionary[int, int] = {}
	for p: ClusterPlan.Placement in _plan(5):
		sizes[p.group] = sizes.get(p.group, 0) + 1
		stones[p.group] = stones.get(p.group, 0) + (1 if p.stone else 0)
	assert_gt(sizes.values().max(), 1)
	for group: int in sizes:
		assert_lte(sizes[group], 4)
		assert_lte(stones[group], 1)
