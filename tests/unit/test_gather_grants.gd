extends GutTest
## GatherGrants: a press is granted once, when its time comes or on a flush, never twice.


func _bundle(id: StringName, count: int) -> Dictionary[StringName, int]:
	var bundle: Dictionary[StringName, int] = {id: count}
	return bundle


func test_a_press_is_granted_when_its_time_comes() -> void:
	var grants := GatherGrants.new()
	grants.press(_bundle(&"ghostwheat", 2), "bush", 0.7)
	assert_true(grants.advance(0.5).is_empty(), "not yet")
	var due: Array[GatherGrants.Grant] = grants.advance(0.3)
	assert_eq(due.size(), 1)
	assert_eq(due[0].bundle, _bundle(&"ghostwheat", 2))
	assert_eq(due[0].source, "bush")
	assert_true(grants.is_empty())
	assert_true(grants.advance(5.0).is_empty(), "granted once")


func test_overlapping_presses_come_due_in_their_own_time() -> void:
	var grants := GatherGrants.new()
	grants.press(_bundle(&"ghostwheat", 1), "a", 0.7)
	grants.advance(0.4)
	grants.press(_bundle(&"cobweb_sugar", 1), "b", 0.7)
	var first: Array[GatherGrants.Grant] = grants.advance(0.4)
	assert_eq(first.size(), 1)
	assert_eq(first[0].source, "a")
	assert_eq(grants.pending_count(), 1)
	var second: Array[GatherGrants.Grant] = grants.advance(0.4)
	assert_eq(second.size(), 1)
	assert_eq(second[0].source, "b")


func test_flush_grants_everything_pending_once() -> void:
	var grants := GatherGrants.new()
	grants.press(_bundle(&"ghostwheat", 1), "a", 0.7)
	grants.press(_bundle(&"cobweb_sugar", 3), "b", 0.7)
	var flushed: Array[GatherGrants.Grant] = grants.flush()
	assert_eq(flushed.size(), 2)
	assert_eq(flushed[0].source, "a", "in press order")
	assert_true(grants.flush().is_empty(), "a second flush grants nothing")
	assert_true(grants.advance(1.0).is_empty(), "nor does time")


func test_an_empty_press_is_not_queued() -> void:
	var grants := GatherGrants.new()
	assert_null(grants.press({} as Dictionary[StringName, int], "spent", 0.7))
	assert_true(grants.is_empty())


func test_the_grant_keeps_its_own_copy_of_the_bundle() -> void:
	var grants := GatherGrants.new()
	var bundle: Dictionary[StringName, int] = _bundle(&"ghostwheat", 1)
	grants.press(bundle, "a", 0.0)
	bundle[&"ghostwheat"] = 9
	assert_eq(grants.flush()[0].bundle, _bundle(&"ghostwheat", 1))


func test_the_presses_of_one_spot_are_a_grant_each_all_flushed_once() -> void:
	var grants := GatherGrants.new()
	var spot := GatherSpotState.new([_amount_of(&"ghostwheat", 3)] as Array[IngredientAmount])
	while not spot.is_depleted():
		grants.press(spot.harvest(), "bush", 0.7)
	assert_eq(grants.pending_count(), 3, "one grant per press")
	var total: int = 0
	for grant: GatherGrants.Grant in grants.flush():
		total += grant.bundle.get(&"ghostwheat", 0)
	assert_eq(total, 3, "the whole spot, once")
	assert_true(grants.flush().is_empty())


func _amount_of(id: StringName, count: int) -> IngredientAmount:
	var ingredient := IngredientData.new()
	ingredient.id = id
	var part := IngredientAmount.new()
	part.ingredient = ingredient
	part.amount = count
	return part
