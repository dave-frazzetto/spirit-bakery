extends GutTest
## What stands in the abyss round a platform (AbyssPlan): glows along every side of the floor and rocks before them, never
## under the floor or above it.

## A room with a corridor going off it, so there is a gap between two arms.
var _floors: Array[Rect2] = [Rect2(0, 0, 30, 10), Rect2(0, 10, 8, 30), Rect2(22, 10, 8, 30)]


func _look() -> AbyssLook:
	var look := AbyssLook.new()
	look.round_platform = true
	look.glow_every = 8.0
	look.glow_depth = Vector2(3.0, 6.0)
	look.glow_off = Vector2(3.0, 6.0)
	look.glow_rocks = 3
	return look


func _glows(seed_value: int) -> Array[AbyssPlan.Glow]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return AbyssPlan.glows(_floors, _look(), rng)


func test_glows_and_their_rocks_stay_below_the_floor_and_beside_it() -> void:
	var rocks: int = 0
	for seed_value: int in 10:
		for glow: AbyssPlan.Glow in _glows(seed_value):
			assert_gt(glow.depth, 0.0, "below the floor, so never drawn over it")
			var away: float = AbyssPlan.distance_to_floor(glow.at, _floors)
			assert_gte(away, AbyssPlan.CLEAR)
			assert_lte(glow.size, away * AbyssPlan.WIDEST + 0.001, "the cliffs do not cut it off")
			for rock: Vector3 in glow.rocks:
				rocks += 1
				assert_between(rock.z, 0.01, glow.depth, "its tip stands out of the glow and stays below the floor")
				assert_gte(AbyssPlan.distance_to_floor(Vector2(rock.x, rock.y), _floors), AbyssPlan.CLEAR)
	assert_gt(rocks, 0)


func test_every_side_of_the_room_has_glows() -> void:
	for seed_value: int in 10:
		var glows: Array[AbyssPlan.Glow] = _glows(seed_value)
		assert_true(glows.any(func(g: AbyssPlan.Glow) -> bool: return g.at.x < 0.0), "left")
		assert_true(glows.any(func(g: AbyssPlan.Glow) -> bool: return g.at.x > 30.0), "right")
		assert_true(glows.any(func(g: AbyssPlan.Glow) -> bool: return g.at.y < 0.0), "far")
		assert_true(glows.any(func(g: AbyssPlan.Glow) -> bool: return g.at.y > 10.0 and g.at.x > 8.0 and g.at.x < 22.0), "gap")


func test_the_same_seed_gives_the_same_glows() -> void:
	var places: Callable = func(glows: Array[AbyssPlan.Glow]) -> Array:
		return glows.map(func(g: AbyssPlan.Glow) -> Array: return [g.at, g.depth, g.size, g.rocks])
	assert_eq(places.call(_glows(4)), places.call(_glows(4)))


func test_spires_keep_their_distance_from_every_floor_and_stand_in_the_gap_too() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var places: PackedVector2Array = AbyssPlan.spires(_floors, 200, 3.0, 12.0, rng)
	assert_gt(places.size(), 100)
	var in_gap: int = 0
	for at: Vector2 in places:
		assert_between(AbyssPlan.distance_to_floor(at, _floors), 3.0, 12.0)
		in_gap += int(at.x > 8.0 and at.x < 22.0 and at.y > 10.0 and at.y < 40.0)
	assert_gt(in_gap, 0)
	assert_eq(AbyssPlan.spires([] as Array[Rect2], 5, 3.0, 12.0, rng).size(), 0)
