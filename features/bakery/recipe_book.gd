class_name RecipeBook
extends Resource
## Designer-ordered list of every recipe and ingredient the bakery shows.
## Add a recipe by creating its .tres and appending it here.

## Recipes in the order the recipe panel lists them.
@export var recipes: Array[RecipeData] = []
## Ingredients in the order the inventory panel lists them.
@export var ingredients: Array[IngredientData] = []
