extends GutTest
## The first room's promise: its gathering spots always add up to the cheapest recipe of the spell book, but its
## Substance, which the room's guard drops.

const NIGHT: int = 8
const ROOM_WORLD: PackedScene = preload("res://features/dungeon/world/room_world.tscn")
const EDGE_ID := &"n0_edge"


func after_each() -> void:
	DayCycle.reset_overrides()


func _ingredient(id: StringName) -> IngredientData:
	var data := IngredientData.new()
	data.id = id
	return data


func _recipe(id: StringName, needs: Dictionary, price: int = 1, slots: int = 2) -> RecipeData:
	var recipe := RecipeData.new()
	recipe.id = id
	recipe.walk_in_price = price
	recipe.slot_cost = slots
	for key: StringName in needs:
		var part := IngredientAmount.new()
		part.ingredient = _ingredient(key)
		part.amount = needs[key]
		recipe.ingredients.append(part)
	return recipe


func _book(recipes: Array[RecipeData]) -> RecipeBook:
	var book := RecipeBook.new()
	book.recipes = recipes
	return book


func _needs(recipe: RecipeData) -> Dictionary[StringName, int]:
	var needs: Dictionary[StringName, int] = {}
	for part: IngredientAmount in recipe.ingredients:
		needs[part.ingredient.id] = needs.get(part.ingredient.id, 0) + part.amount
	return needs


func test_cheapest_takes_the_fewest_ingredients_then_the_lower_price() -> void:
	var big: RecipeData = _recipe(&"big", {&"a": 5}, 1)
	var dear: RecipeData = _recipe(&"dear", {&"a": 1, &"b": 2}, 9)
	var cheap: RecipeData = _recipe(&"cheap", {&"c": 3}, 2)
	assert_eq(RecipeSupply.cheapest(_book([big, dear, cheap]), NIGHT), cheap)


func test_cheapest_skips_what_cannot_be_baked() -> void:
	var long: RecipeData = _recipe(&"long", {&"a": 1}, 1, NIGHT + 1)
	var empty: RecipeData = _recipe(&"empty", {})
	var fine: RecipeData = _recipe(&"fine", {&"a": 4})
	assert_eq(RecipeSupply.cheapest(_book([long, empty, null, fine]), NIGHT), fine)
	assert_null(RecipeSupply.cheapest(_book([long, empty]), NIGHT))


func test_split_never_leaves_an_ingredient_out() -> void:
	for needs: Dictionary in [{&"a": 1}, {&"a": 2}, {&"a": 2, &"b": 1}, {&"a": 7, &"b": 1, &"c": 9}]:
		var recipe: RecipeData = _recipe(&"r", needs)
		var units: int = RecipeSupply.ingredient_count(recipe)
		for per_spot: int in [1, 2, 5]:
			for places: int in [1, 2, 6]:
				var spots: Array[Array] = RecipeSupply.split(recipe, per_spot, places)
				var total: Dictionary[StringName, int] = {}
				for yields: Array in spots:
					assert_false(yields.is_empty(), "no empty spot")
					for part: IngredientAmount in yields:
						total[part.ingredient.id] = total.get(part.ingredient.id, 0) + part.amount
				assert_eq(total, _needs(recipe), "%s at %d per spot, %d places" % [needs, per_spot, places])
				assert_lte(spots.size(), places)
				if units >= 2 and places >= 2:
					assert_gte(spots.size(), 2, "several spots")


func test_split_leaves_the_fight_only_ingredient_to_the_guard() -> void:
	var recipe: RecipeData = _recipe(&"r", {&"a": 2, &"substance": 3})
	var substance: IngredientData = _ingredient(&"substance")
	assert_eq(RecipeSupply.units_of(recipe, substance), 3)
	var total: Dictionary[StringName, int] = {}
	for yields: Array in RecipeSupply.split(recipe, 2, 6, substance):
		for part: IngredientAmount in yields:
			total[part.ingredient.id] = total.get(part.ingredient.id, 0) + part.amount
	assert_eq(total, {&"a": 2} as Dictionary[StringName, int], "no spot gives substance")


## Loads the real edge room with [param book] (null: the game's own) and the game's dungeon settings.
func _edge(book: RecipeBook) -> RoomWorld:
	DayCycle.book_override = book
	var map: DungeonMapData = DungeonTestSupport.load_map()
	var node: MapNodeData = map.get_node_data(EDGE_ID)
	var world: RoomWorld = ROOM_WORLD.instantiate() as RoomWorld
	world.preview_layout = null
	add_child_autofree(world)
	world.load_room(node.room, node, map.get_next_nodes(EDGE_ID), _settings())
	return world


func _settings() -> DungeonSettings:
	return load("res://data/dungeon/dungeon_settings.tres") as DungeonSettings


func _harvest(world: RoomWorld) -> Dictionary[StringName, int]:
	var total: Dictionary[StringName, int] = {}
	for spot: GatheringSpot in world.get_gathering_spots():
		while not spot.is_depleted():
			var bundle: Dictionary[StringName, int] = world.harvest(spot)
			for id: StringName in bundle:
				total[id] = total.get(id, 0) + bundle[id]
	return total


func test_the_edge_room_bakes_the_cheapest_recipe_of_any_book() -> void:
	var night := load("res://data/night_shift/night_config.tres") as NightConfig
	var books: Array[RecipeBook] = [null,
			_book([_recipe(&"odd", {&"x": 3, &"y": 2})]),
			_book([_recipe(&"huge", {&"a": 20, &"b": 11, &"c": 1})])]
	for book: RecipeBook in books:
		var world: RoomWorld = _edge(book)
		var recipe: RecipeData = RecipeSupply.cheapest(DayCycle.book(), night.total_slots)
		assert_not_null(recipe, "the book has a recipe to bake")
		assert_gte(world.get_gathering_spots().size(), 2, "several spots")
		var pantry: Dictionary[StringName, int] = _harvest(world)
		var substance: StringName = _settings().substance.id
		assert_false(pantry.has(substance), "no spot gives substance")
		# The guard's win pays at least the recipe's substance.
		pantry[substance] = pantry.get(substance, 0) + world.get_supply_substance()
		var planner := ShiftPlanner.new([recipe] as Array[RecipeData], pantry, night.total_slots)
		assert_eq(planner.block_reason(recipe), &"", "the planner accepts %s" % recipe.id)


func test_a_resumed_edge_room_keeps_gathered_spots_empty_but_not_those_of_a_changed_recipe() -> void:
	var old: RecipeBook = _book([_recipe(&"old", {&"x": 3, &"y": 2})])
	var world: RoomWorld = _edge(old)
	_harvest(world)
	var saved: Dictionary = world.snapshot_state()
	var same: RoomWorld = _edge(old)
	same.restore_state(saved)
	assert_true(_harvest(same).is_empty(), "gathered stays gathered")
	var changed_book: RecipeBook = _book([_recipe(&"new", {&"z": 4})])
	var changed: RoomWorld = _edge(changed_book)
	changed.restore_state(saved)
	assert_eq(_harvest(changed), _needs(changed_book.recipes[0]), "the new recipe is there in full")
