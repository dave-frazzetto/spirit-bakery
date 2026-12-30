extends GutTest
## The ingredient hidden in the tall grass: about the share of rooms the settings ask for, the same for the same seed, well
## inside a patch, on ground the witch can reach and off the ways to the doors.

const SEEDS := 300

var _floors: Array[Rect2] = [Rect2(0, 0, 30, 20)]
var _spawn := Vector2(2, 18)
var _doors: Array[Vector2] = [Vector2(28, 18)]
var _none: Array[Rect2] = []


func _settings(share: float = 0.5) -> IngredientDropSettings:
	var settings := IngredientDropSettings.new()
	settings.grass_share = share
	for id: StringName in [&"a", &"b"]:
		var ingredient := IngredientData.new()
		ingredient.id = id
		settings.ingredients.append(ingredient)
	return settings


func _patch(at: Vector2) -> TallGrassPlan.Patch:
	var patch := TallGrassPlan.Patch.new()
	patch.center = at
	patch.radii = Vector2(2, 1.4)
	return patch


func _roll(settings: IngredientDropSettings, seed_value: int, patches: Array[TallGrassPlan.Patch],
		solids: Array[Rect2] = _none) -> HiddenIngredientPlan.Hidden:
	return HiddenIngredientPlan.roll(settings, 1, seed_value, patches, _floors, solids, _spawn, _doors)


func test_the_share_decides_how_many_rooms_have_one() -> void:
	var patches: Array[TallGrassPlan.Patch] = [_patch(Vector2(8, 6)), _patch(Vector2(20, 6))]
	for share: float in [0.0, 0.5, 1.0]:
		var found: int = 0
		for seed_value: int in SEEDS:
			found += 1 if _roll(_settings(share), hash(seed_value), patches) != null else 0
		assert_almost_eq(found / float(SEEDS), share, 0.1 if share == 0.5 else 0.0, "share %.1f" % share)


func test_the_same_seed_hides_the_same_and_seeds_differ() -> void:
	var patches: Array[TallGrassPlan.Patch] = [_patch(Vector2(8, 6)), _patch(Vector2(20, 6))]
	var ingredients: Dictionary[StringName, bool] = {}
	var used: Dictionary[int, bool] = {}
	for seed_value: int in 40:
		var one: HiddenIngredientPlan.Hidden = _roll(_settings(1.0), hash(seed_value), patches)
		var two: HiddenIngredientPlan.Hidden = _roll(_settings(1.0), hash(seed_value), patches)
		assert_eq(one.at, two.at)
		assert_eq(one.ingredient.id, two.ingredient.id)
		ingredients[one.ingredient.id] = true
		used[0 if patches[0].contains(one.at) else 1] = true
	assert_eq(ingredients.size(), 2, "either ingredient")
	assert_eq(used.size(), 2, "either patch")


func test_it_lies_well_inside_a_patch() -> void:
	var settings: IngredientDropSettings = _settings(1.0)
	var patch: TallGrassPlan.Patch = _patch(Vector2(8, 6))
	for seed_value: int in 60:
		var hidden: HiddenIngredientPlan.Hidden = _roll(settings, hash(seed_value), [patch])
		assert_lte(((hidden.at - patch.center) / patch.radii).length(), settings.grass_inside + 0.001)


func test_it_keeps_off_the_ways_to_the_doors() -> void:
	# One patch across the straight way from the spawn to the door, one far from it.
	var on_way: TallGrassPlan.Patch = _patch(Vector2(15, 18))
	var aside: TallGrassPlan.Patch = _patch(Vector2(15, 6))
	for seed_value: int in 40:
		assert_null(_roll(_settings(1.0), hash(seed_value), [on_way]), "nothing on the way")
		assert_true(aside.contains(_roll(_settings(1.0), hash(seed_value), [on_way, aside]).at))


func test_it_never_lies_where_the_witch_cannot_go() -> void:
	# A wall right across the floor cuts the patch behind it off.
	var wall: Array[Rect2] = [Rect2(0, 9, 30, 1)]
	var gap: Array[Rect2] = [Rect2(0, 9, 26, 1)]
	var behind: Array[TallGrassPlan.Patch] = [_patch(Vector2(8, 4))]
	assert_null(_roll(_settings(1.0), 1, behind, wall))
	assert_not_null(_roll(_settings(1.0), 1, behind, gap), "reached through the gap")


func test_no_grass_or_no_ingredient_hides_nothing() -> void:
	assert_null(_roll(_settings(1.0), 1, []))
	var empty := IngredientDropSettings.new()
	empty.grass_share = 1.0
	assert_null(_roll(empty, 1, [_patch(Vector2(8, 6))]))
