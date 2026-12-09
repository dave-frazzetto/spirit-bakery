class_name PlanDropBox
extends PanelContainer
## The shift plan box (Night Shift SDD 11.4): accepts recipes dragged from the
## list and reports them; the panel adds the batch through the planner. Batches
## dragged inside the box are ignored (dropping them outside removes them). Plan lines it does not accept pass up
## to the panel when its mouse filter is Pass (the stage cauldron), so a drop there removes them too.

## Emitted when a recipe from the list is dropped on the box.
signal recipe_dropped(recipe: RecipeData)


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and (data as Dictionary).get(&"kind") == RecipeRow.DRAG_KIND


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	var recipe: RecipeData = (data as Dictionary).get(&"recipe") as RecipeData
	if recipe != null:
		recipe_dropped.emit(recipe)
