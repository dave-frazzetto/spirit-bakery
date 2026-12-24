extends GutTest
## GatherSpotState: every spot takes exactly three presses, each giving a third of what it holds (ADR
## gathering-spots-take-three-presses-each-giving-a-third).


func _amount(id: StringName, count: int) -> IngredientAmount:
	var ingredient := IngredientData.new()
	ingredient.id = id
	var part := IngredientAmount.new()
	part.ingredient = ingredient
	part.amount = count
	return part


func test_a_spot_takes_three_presses_of_a_third_each() -> void:
	var yields: Array[IngredientAmount] = [_amount(&"flour", 6)]
	var spot := GatherSpotState.new(yields)
	assert_eq(spot.presses_left, GatherSpotState.PRESSES)
	for i: int in GatherSpotState.PRESSES:
		assert_false(spot.is_depleted(), "press %d is still there" % i)
		assert_eq(spot.next_bundle(), {&"flour": 2} as Dictionary[StringName, int], "the prompt shows the next press")
		assert_eq(spot.harvest(), {&"flour": 2} as Dictionary[StringName, int])
	assert_true(spot.is_depleted())
	assert_true(spot.harvest().is_empty(), "nothing once depleted")
	assert_eq(spot.presses_left, 0, "stays at zero")


func test_the_presses_add_up_to_any_amount() -> void:
	for total: int in [1, 2, 3, 4, 5, 7, 9, 10]:
		var yields: Array[IngredientAmount] = [_amount(&"flour", total)]
		var spot := GatherSpotState.new(yields)
		var sum: int = 0
		while not spot.is_depleted():
			sum += spot.harvest().get(&"flour", 0)
		assert_eq(sum, total, "%d units over three presses" % total)


func test_amounts_round_up_to_sets_of_three() -> void:
	assert_eq(GatherSpotState.round_up_to_sets(0), 0)
	assert_eq(GatherSpotState.round_up_to_sets(1), 3)
	assert_eq(GatherSpotState.round_up_to_sets(3), 3)
	assert_eq(GatherSpotState.round_up_to_sets(4), 6)
	assert_eq(GatherSpotState.round_up_to_sets(9), 9)


func test_a_resumed_spot_gives_only_what_its_presses_left_hold() -> void:
	var yields: Array[IngredientAmount] = [_amount(&"sugar", 9)]
	var first := GatherSpotState.new(yields)
	first.harvest()
	var resumed := GatherSpotState.new(yields)
	resumed.presses_left = first.presses_left
	assert_eq(resumed.presses_made(), 1)
	var rest: int = 0
	while not resumed.is_depleted():
		rest += resumed.harvest().get(&"sugar", 0)
	assert_eq(rest, 6, "two presses of three left")
