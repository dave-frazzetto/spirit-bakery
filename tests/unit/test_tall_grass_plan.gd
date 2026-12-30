extends GutTest
## The patches of tall grass: the same for the same room, thick, on the floor, and clear of what they must not cover, more so
## on the camera's side. Only the sunken forest has them.

const BIOMES := "res://data/dungeon/biomes/"

var _floors: Array[Rect2] = [Rect2(0, 0, 14, 16), Rect2(14, 0, 14, 16)]
var _walls: Array[Rect2] = [Rect2(6, 6, 2, 2)]
var _things: Array[Rect2] = [Rect2(18, 3, 3, 1)]
var _circles: Array[Vector3] = [Vector3(12, 10, 0.7), Vector3(22, 11, 0.8)]


func _rules() -> TallGrassSet:
	var rules := TallGrassSet.new()
	rules.patches_per_100_square_metres = 2.0
	rules.patch_spacing = 4.0
	return rules


func _plan(seed_value: int, rules: TallGrassSet = _rules()) -> Array[TallGrassPlan.Patch]:
	return TallGrassPlan.plan(_floors, _walls, _things, _circles, rules, 3, 2, seed_value)


func _all(patch: TallGrassPlan.Patch) -> Array[ClusterPlan.Placement]:
	return patch.blades + patch.rim


func _places(patches: Array[TallGrassPlan.Patch]) -> Array:
	return patches.map(func(patch: TallGrassPlan.Patch) -> Array:
			return [patch.center, patch.radii, _all(patch).map(func(p: ClusterPlan.Placement) -> Array: return [p.at, p.piece])])


func test_same_seed_gives_the_same_patches() -> void:
	assert_eq(_places(_plan(5)), _places(_plan(5)))
	assert_ne(_places(_plan(5)), _places(_plan(6)))


func test_patches_are_clear_of_everything_and_more_so_towards_the_camera() -> void:
	var rules: TallGrassSet = _rules()
	var found: int = 0
	for seed_value: int in 20:
		for patch: TallGrassPlan.Patch in _plan(seed_value):
			found += 1
			var places: Array[Vector2] = [patch.center]
			for p: ClusterPlan.Placement in _all(patch):
				places.append(p.at)
			for at: Vector2 in places:
				assert_true(Rect2(0, 0, 28, 16).grow(0.001 - rules.clear_edge).has_point(at), "off the floor's end: %s" % at)
				assert_false(_walls[0].grow(rules.clear_edge - 0.001).has_point(at), "off the wall: %s" % at)
				assert_false(_things[0].grow_individual(rules.clear, rules.clear, rules.clear, rules.clear_camera_side)
						.grow(-0.001).has_point(at), "off the thing: %s" % at)
				for circle: Vector3 in _circles:
					var middle := Vector2(circle.x, circle.y)
					assert_gte(at.distance_to(middle), circle.z + rules.clear - 0.001)
					if absf(at.x - middle.x) < 0.05 and at.y > middle.y:
						assert_gte(at.y - middle.y, circle.z + rules.clear_camera_side - 0.05, "in front of it")
	assert_gt(found, 20, "there is room for patches")


func test_a_patch_is_thick_with_low_grass_only_round_it() -> void:
	for patch: TallGrassPlan.Patch in _plan(5):
		assert_true(patch.contains(patch.center))
		assert_gt(patch.blades.size(), 10)
		assert_gt(patch.rim.size(), 0)
		for p: ClusterPlan.Placement in patch.blades:
			assert_true(patch.contains(p.at))
			assert_true(patch.bounds().grow(0.001).has_point(p.at))
		for p: ClusterPlan.Placement in patch.rim:
			assert_false(patch.contains(p.at))


func test_no_place_means_no_patch() -> void:
	var small: Array[Rect2] = [Rect2(0, 0, 1, 1)]
	var none: Array[Rect2] = []
	var no_circles: Array[Vector3] = []
	assert_eq(TallGrassPlan.plan(small, none, none, no_circles, _rules(), 3, 2, 1).size(), 0)
	assert_eq(TallGrassPlan.plan(none, none, none, no_circles, _rules(), 3, 2, 1).size(), 0)


func test_only_the_forest_has_tall_grass_and_every_drawing_of_it_is_shown() -> void:
	for file: String in ResourceLoader.list_directory(BIOMES):
		var biome := load(BIOMES + file) as DungeonBiome
		if biome == null:
			continue
		assert_eq(biome.tall_grass != null, biome.id == &"forest", String(biome.id))
		if biome.tall_grass != null:
			assert_gt(biome.tall_grass.pieces.size(), 0)
			for art: SceneryArt in biome.tall_grass.pieces:
				assert_false(art.is_placeholder())
				assert_lte(art.pixel_size().y, ClusterField.MAX_TALL_HEIGHT, String(art.id))
