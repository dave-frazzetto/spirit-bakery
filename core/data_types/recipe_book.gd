class_name RecipeBook
extends Resource
## Designer-ordered list of every recipe and ingredient the bakery shows.
## Add a recipe by creating its .tres and appending it here.

## Every recipe of the game. The spell book lists them by price instead ([method recipes_by_price]); this order breaks its
## ties and is the one every other screen uses.
@export var recipes: Array[RecipeData] = []
## Ingredients in the order the inventory panel lists them.
@export var ingredients: Array[IngredientData] = []


## Pastries of [param stock] (recipe id -> count) a cafe guest could buy: those of a recipe of this book that guests
## want (demand weight above 0).
func count_sellable(stock: Dictionary[StringName, int]) -> int:
	var count: int = 0
	for id: StringName in stock:
		if id != &"" and stock[id] > 0 and recipes.any(func(recipe: RecipeData) -> bool:
				return recipe != null and recipe.id == id and recipe.demand_weight > 0.0):
			count += stock[id]
	return count


## The recipes from the cheapest to the dearest by selling price, equal prices in the order of [member recipes]. A new
## array: the book itself is never reordered.
func recipes_by_price() -> Array[RecipeData]:
	var out: Array[RecipeData] = recipes.duplicate()
	# sort_custom is not stable: equal prices compare by their place in the book.
	out.sort_custom(func(a: RecipeData, b: RecipeData) -> bool:
		if a.walk_in_price != b.walk_in_price:
			return a.walk_in_price < b.walk_in_price
		return recipes.find(a) < recipes.find(b))
	return out
