class_name CustomerOrder
extends RefCounted
## One spirit's order for the day (PRD bakery-day-loop FR-4). Built fresh each day by OrderGenerator; the recipe is
## shared and never mutated.

var customer_name: String = ""
var customer_color: Color = Color.WHITE
var recipe: RecipeData
var quantity: int = 0
## Obols paid when the order is filled: recipe.order_price x quantity.
var reward: int = 0


func _init(p_recipe: RecipeData = null, p_quantity: int = 0, p_name: String = "", p_color: Color = Color.WHITE) -> void:
	recipe = p_recipe
	quantity = p_quantity
	customer_name = p_name
	customer_color = p_color
	reward = (recipe.order_price * quantity) if recipe != null else 0


## Batches the night shift must bake for this order at the base yield.
func batches_needed() -> int:
	if recipe == null or quantity <= 0:
		return 0
	return ceili(float(quantity) / float(maxi(recipe.base_yield, 1)))


## Night slots those batches take.
func slots_needed() -> int:
	if recipe == null:
		return 0
	return batches_needed() * recipe.slot_cost


## Ingredient id -> amount for [method batches_needed] batches.
func ingredients_needed() -> Dictionary[StringName, int]:
	var needs: Dictionary[StringName, int] = {}
	if recipe == null:
		return needs
	var batches: int = batches_needed()
	for part: IngredientAmount in recipe.ingredients:
		if part == null or part.ingredient == null:
			continue
		needs[part.ingredient.id] = needs.get(part.ingredient.id, 0) + part.amount * batches
	return needs


## Recipe id, or &"" without a recipe.
func recipe_id() -> StringName:
	return recipe.id if recipe != null else &""
