@tool
class_name RecipeSupplySpots
extends Node3D
## Gathering spots that always add up to the cheapest recipe of the spell book, whatever the book holds today
## ([RecipeSupply]), but its Substance: that comes from fights only, and the room's guard drops what the recipe needs
## ([member substance_needed]). Every [Marker3D] child is a place a spot may stand, used in tree order; [RoomWorld] calls
## [method build] when it loads the room. The recipes decide what the spots give: nothing here needs editing when they change.

const SPOT_SCENE: PackedScene = preload("res://features/dungeon/world/gathering_spot.tscn")

## The night the recipe must fit (its slots).
@export var night: NightConfig = preload("res://data/night_shift/night_config.tres")
## Ingredients per spot to aim for; more when the recipe needs more than the places can hold.
@export_range(1, 10) var ingredients_per_spot: int = 2
## Look of the spots.
@export var color: Color = Color(0.55, 0.36, 0.2)
@export var decoration: PlaceholderPainter.Decoration = PlaceholderPainter.Decoration.BARREL_HOOPS
@export var block_size: Vector2 = Vector2(0.9, 1.0)


## Substance the recipe built for needs (the room's guard drops at least this much); 0 before [method build].
var substance_needed: int = 0


## Places the spots for the cheapest recipe of [param book]; [param substance] (the fight-only ingredient) gets no spot.
func build(book: RecipeBook, substance: IngredientData = null) -> void:
	var places: Array[Marker3D] = _places()
	var recipe: RecipeData = RecipeSupply.cheapest(book, night.total_slots)
	substance_needed = RecipeSupply.units_of(recipe, substance)
	var bundles: Array[Array] = RecipeSupply.split(recipe, ingredients_per_spot, places.size(), substance)
	if bundles.is_empty():
		push_warning("RecipeSupplySpots: no recipe to supply, or no Marker3D to place a spot at")
	for i: int in bundles.size():
		var spot := SPOT_SCENE.instantiate() as GatheringSpot
		spot.yields.assign(bundles[i])
		spot.roll_by_depth = false
		spot.presses = 1
		spot.color = color
		spot.decoration = decoration
		spot.block_size = block_size
		spot.name = _spot_name(i, spot.yields)
		spot.transform = places[i].transform
		add_child(spot)


## A save finds a spot by its path. The name says what the spot gives, so when the recipes change between saving and
## resuming, an emptied spot of the old recipe never empties one of the new recipe.
static func _spot_name(index: int, yields: Array[IngredientAmount]) -> String:
	var text: String = "Supply%d" % index
	for part: IngredientAmount in yields:
		text += "_%s_%d" % [part.ingredient.id, part.amount]
	return text.validate_node_name()


func _places() -> Array[Marker3D]:
	var places: Array[Marker3D] = []
	for child: Node in get_children():
		if child is Marker3D:
			places.append(child as Marker3D)
	return places


func _get_configuration_warnings() -> PackedStringArray:
	var warnings := PackedStringArray()
	if _places().size() < 2:
		warnings.append("Add at least two Marker3D children: the places where the spots may stand.")
	return warnings
