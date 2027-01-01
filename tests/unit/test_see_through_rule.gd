extends GutTest
## SeeThroughRule: a pillar turns see-through while it hides something, or fills the view, and comes back afterwards.

const CAMERA: Array[Vector3] = [Vector3(0, 6, 6)]

var settings: SeeThroughSettings
var rule: SeeThroughRule


func before_each() -> void:
	settings = SeeThroughSettings.new()
	settings.hold_seconds = 0.3
	settings.camera_clearance = 1.0
	# One pillar in the middle, one far to the side.
	var pillars: Array[FightOcclusion.Candidate] = []
	for x: float in [0.0, 12.0]:
		var pillar := FightOcclusion.Candidate.make(AABB(Vector3(x - 0.5, 0.75, -0.5), Vector3(1, 30, 1)))
		pillar.counts_when_touched = true
		pillars.append(pillar)
	rule = SeeThroughRule.new(settings, pillars)


func _at(x: float, z: float) -> Array[FightOcclusion.ActorBox]:
	return [FightOcclusion.ActorBox.make(Vector3(x, 0, z), 1.0, 0.4)]


func test_the_pillar_in_front_of_her_turns_see_through_and_the_other_does_not() -> void:
	assert_true(rule.update(0.1, CAMERA, _at(0, -2)))
	assert_eq(rule.see_through(), [0] as Array[int])


func test_standing_right_behind_it_counts_and_standing_before_it_does_not() -> void:
	rule.update(0.1, CAMERA, _at(0, -0.6))
	assert_eq(rule.see_through(), [0] as Array[int])
	before_each()
	assert_false(rule.update(0.1, CAMERA, _at(0, 1.5)))


func test_it_comes_back_only_after_the_hold() -> void:
	rule.update(0.1, CAMERA, _at(0, -2))
	assert_false(rule.update(0.1, CAMERA, _at(5, -2)), "still see-through just after she stepped out")
	assert_eq(rule.see_through(), [0] as Array[int])
	assert_true(rule.update(0.3, CAMERA, _at(5, -2)))
	assert_eq(rule.see_through(), [] as Array[int])


func test_any_camera_of_a_fight_counts() -> void:
	var cameras: Array[Vector3] = [Vector3(-8, 4, 6), CAMERA[0]]
	rule.update(0.1, cameras, _at(0, -3))
	assert_eq(rule.see_through(), [0] as Array[int])


func test_a_pillar_right_at_the_camera_turns_see_through_with_nothing_behind() -> void:
	rule.update(0.1, [Vector3(12, 5, 1.2)], _at(12, 8))
	assert_eq(rule.see_through(), [1] as Array[int])


func test_a_thing_counts_only_near_the_witch() -> void:
	assert_true(SeeThroughRule.is_near(Vector3.ZERO, Vector3(3, 5, 4), 5.0), "height does not matter")
	assert_false(SeeThroughRule.is_near(Vector3.ZERO, Vector3(3, 0, 4.1), 5.0))


func test_a_drawing_that_turns_to_the_camera_is_tested_in_the_screens_axes() -> void:
	var column := FightOcclusion.Candidate.make(AABB(Vector3(-0.5, 0.0, -0.05), Vector3(1, 30, 0.1)))
	column.faces_camera = true
	column.counts_when_touched = true
	var one: Array[FightOcclusion.Candidate] = [column]
	rule = SeeThroughRule.new(settings, one)
	var down: Array[Basis] = [Basis.from_euler(Vector3(-PI / 4.0, 0, 0))]
	var camera: Array[Vector3] = [Vector3(0, 10, 10)]
	assert_false(rule.update(0.1, camera, _at(3, -2), down), "beside it on screen")
	assert_true(rule.update(0.1, camera, _at(0, -2), down), "behind it on screen")


func test_settled_means_that_the_same_look_again_changes_nothing() -> void:
	assert_true(rule.is_settled(), "nothing is see-through")
	rule.update(0.1, CAMERA, _at(0, -2))
	assert_true(rule.is_settled(), "it still hides her")
	assert_false(rule.update(0.5, CAMERA, _at(0, -2)))
	rule.update(0.1, CAMERA, _at(5, -2))
	assert_false(rule.is_settled(), "it waits to come back")
	rule.update(0.3, CAMERA, _at(5, -2))
	assert_true(rule.is_settled())
