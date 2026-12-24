class_name PlanDropBox
extends PanelContainer
## The right page's plan area (PRD bake-plan-slots FR-2): accepts recipes dragged from the left page and reports them;
## the panel plans one pastry through the planner. A filled slot dragged and dropped back inside the area stays where
## it was (dropping it anywhere else empties it).

## Emitted when a recipe from the list is dropped on the box.
signal recipe_dropped(recipe: RecipeData)


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if not data is Dictionary:
		return false
	var kind: Variant = (data as Dictionary).get(&"kind")
	return kind == RecipeRow.DRAG_KIND or kind == PlanSlotView.DRAG_KIND


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	var recipe: RecipeData = (data as Dictionary).get(&"recipe") as RecipeData
	if recipe != null:
		recipe_dropped.emit(recipe)
