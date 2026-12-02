extends GutTest
## GatherSpotState: a fixed bundle per press until the presses run out.


func _amount(id: StringName, count: int) -> IngredientAmount:
	var ingredient := IngredientData.new()
	ingredient.id = id
	var part := IngredientAmount.new()
	part.ingredient = ingredient
	part.amount = count
	return part


func test_each_press_gives_the_yields_until_depleted() -> void:
	var yields: Array[IngredientAmount] = [_amount(&"flour", 2), _amount(&"sugar", 1)]
	var spot := GatherSpotState.new(yields, 2)
	assert_eq(spot.presses_left, 2)
	assert_eq(spot.harvest(), {&"flour": 2, &"sugar": 1})
	assert_false(spot.is_depleted())
	assert_eq(spot.harvest(), {&"flour": 2, &"sugar": 1})
	assert_true(spot.is_depleted())
	assert_eq(spot.presses_left, 0)
	assert_true(spot.harvest().is_empty(), "nothing once depleted")
	assert_eq(spot.presses_left, 0, "stays at zero")


func test_a_spot_without_presses_is_depleted_from_the_start() -> void:
	var yields: Array[IngredientAmount] = [_amount(&"flour", 1)]
	var spot := GatherSpotState.new(yields, 0)
	assert_true(spot.is_depleted())
	assert_true(spot.harvest().is_empty())
