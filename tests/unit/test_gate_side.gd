extends GutTest
## Which gate drawing a door wears, from the way it faces.


func _facing(degrees: float) -> Vector3:
	return Basis(Vector3.UP, deg_to_rad(degrees)) * Vector3(0, 0, 1)


func test_the_four_walls() -> void:
	assert_eq(GateSide.view_of(_facing(0.0)), GateSide.View.FRONT, "north wall")
	assert_eq(GateSide.view_of(_facing(180.0)), GateSide.View.LOW, "south wall")
	assert_eq(GateSide.view_of(_facing(-90.0)), GateSide.View.SIDE, "east wall")
	assert_eq(GateSide.view_of(_facing(90.0)), GateSide.View.SIDE, "west wall")


func test_a_tilted_door_keeps_its_nearest_view() -> void:
	assert_eq(GateSide.view_of(_facing(20.0)), GateSide.View.FRONT)
	assert_eq(GateSide.view_of(_facing(160.0)), GateSide.View.LOW)
	assert_eq(GateSide.view_of(_facing(-70.0)), GateSide.View.SIDE)


func test_only_the_right_rim_is_mirrored() -> void:
	assert_true(GateSide.is_mirrored(_facing(-90.0)), "east wall")
	assert_false(GateSide.is_mirrored(_facing(90.0)), "west wall")
	assert_false(GateSide.is_mirrored(_facing(0.0)))
	assert_false(GateSide.is_mirrored(_facing(180.0)))
