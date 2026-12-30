extends GutTest
## GatherSpotState: one press gives exactly one unit, so a spot takes as many presses as it holds (ADR
## one-press-gives-one-ingredient-and-a-room-s-spots-share-its-total).


func _amount(id: StringName, count: int) -> IngredientAmount:
	var ingredient := IngredientData.new()
	ingredient.id = id
	var part := IngredientAmount.new()
	part.ingredient = ingredient
	part.amount = count
	return part


func test_every_press_gives_one_until_the_spot_is_empty() -> void:
	for total: int in [1, 2, 3, 7]:
		var spot := GatherSpotState.new([_amount(&"flour", total)] as Array[IngredientAmount])
		assert_eq(spot.presses_left, total, "one press per unit")
		for i: int in total:
			assert_false(spot.is_depleted(), "press %d of %d is still there" % [i, total])
			assert_eq(spot.next_bundle(), {&"flour": 1} as Dictionary[StringName, int])
			assert_eq(spot.harvest(), {&"flour": 1} as Dictionary[StringName, int])
		assert_true(spot.is_depleted())
		assert_true(spot.harvest().is_empty(), "nothing once depleted")
		assert_eq(spot.presses_left, 0, "stays at zero")


func test_a_spot_with_two_kinds_empties_one_after_the_other() -> void:
	var spot := GatherSpotState.new([_amount(&"flour", 2), _amount(&"sugar", 1)] as Array[IngredientAmount])
	var given: Array[StringName] = []
	while not spot.is_depleted():
		given.append_array(spot.harvest().keys())
	assert_eq(given, [&"flour", &"flour", &"sugar"] as Array[StringName])


func test_a_spot_with_nothing_to_give_is_empty() -> void:
	assert_true(GatherSpotState.new().is_depleted())


func test_a_resumed_spot_gives_only_what_its_presses_left_hold() -> void:
	var resumed := GatherSpotState.new([_amount(&"sugar", 3)] as Array[IngredientAmount])
	resumed.resume(2)
	assert_eq(resumed.presses_made(), 1)
	var rest: int = 0
	while not resumed.is_depleted():
		rest += resumed.harvest().get(&"sugar", 0)
	assert_eq(rest, 2)
	resumed.resume(9)
	assert_eq(resumed.presses_left, 3, "never more than it holds")
	resumed.resume(-1)
	assert_eq(resumed.presses_left, 0)
