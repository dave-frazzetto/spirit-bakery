extends GutTest
## Data invariants of the item icons, and the blink's frame timing.


func _scan(dir: String) -> Array[Resource]:
	var found: Array[Resource] = []
	for file: String in DirAccess.get_files_at(dir):
		if file.ends_with(".tres"):
			var res: Resource = load(dir + file)
			if res is IngredientData or res is RecipeData:
				found.append(res)
	return found


## An item without a picture is drawn as a block of its own colour ([ItemIcon]), so it needs one.
func test_every_ingredient_and_recipe_has_an_icon_or_its_own_colour() -> void:
	var items: Array[Resource] = _scan("res://data/ingredients/") + _scan("res://data/recipes/")
	assert_false(items.is_empty(), "something was scanned")
	for item: Resource in items:
		var blank: Resource = (item.get_script() as Script).new()
		assert_true(item.get(&"icon") != null or item.get(&"placeholder_color") != blank.get(&"placeholder_color"),
				"%s has an icon or a placeholder colour" % item.get(&"id"))


func test_blink_sequence_and_timing() -> void:
	var animation := IconAnimation.new()
	var open := PlaceholderTexture2D.new()
	var half := PlaceholderTexture2D.new()
	var closed := PlaceholderTexture2D.new()
	animation.frames = [open, half, closed]
	var seq: Array[Texture2D] = animation.blink_sequence()
	assert_eq(seq, [half, closed, half] as Array[Texture2D], "down, then back up")
	assert_eq(IconAnimation.sequence_index(0.0, 0.3, 3), 0)
	assert_eq(IconAnimation.sequence_index(0.15, 0.3, 3), 1)
	assert_eq(IconAnimation.sequence_index(0.29, 0.3, 3), 2)
	assert_eq(IconAnimation.sequence_index(0.3, 0.3, 3), -1, "over: back to rest")
