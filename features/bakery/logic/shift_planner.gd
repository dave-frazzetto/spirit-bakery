class_name ShiftPlanner
extends RefCounted
## Night shift planning state (Night Shift SDD 11.5, 11.7, 16.3). Holds the
## batches chosen tonight against a slot budget and an ingredient inventory.
## The planning UI only reads from it and sends add / remove requests, so
## double click, drag and the X button share one code path. Ingredients are
## only reserved here; nothing in GameState changes.

## Emitted after a batch was added or removed.
signal changed()

## Why a recipe cannot be added (empty when it can).
const BLOCK_NONE: StringName = &""
const BLOCK_SLOTS: StringName = &"slots"
const BLOCK_INGREDIENTS: StringName = &"ingredients"

var _recipes: Array[RecipeData] = []
var _inventory: Dictionary[StringName, int] = {}
var _total_slots: int = 0
var _batches: Array[RecipeData] = []


## [param inventory] maps ingredient id to count (for example GameState.ingredients);
## it is copied, so later changes to it do not affect the planner.
func _init(recipes: Array[RecipeData] = [], inventory: Dictionary = {}, total_slots: int = 8) -> void:
	_recipes = recipes.duplicate()
	for id: Variant in inventory:
		_inventory[StringName(id)] = int(inventory[id])
	_total_slots = total_slots


## Every known recipe, in list order.
func recipes() -> Array[RecipeData]:
	return _recipes.duplicate()


## The planned batches, in plan order (copy).
func batches() -> Array[RecipeData]:
	return _batches.duplicate()


func total_slots() -> int:
	return _total_slots


func used_slots() -> int:
	var used: int = 0
	for recipe: RecipeData in _batches:
		used += recipe.slot_cost
	return used


func remaining_slots() -> int:
	return _total_slots - used_slots()


func is_empty() -> bool:
	return _batches.is_empty()


## Ingredient id -> amount reserved by the current plan.
func reserved_ingredients() -> Dictionary[StringName, int]:
	return plan().reserved_ingredients()


## How many of [param id] are left after the current plan's reservations.
func remaining_ingredient(id: StringName) -> int:
	return _inventory.get(id, 0) - reserved_ingredients().get(id, 0)


## &"" when [param recipe] can be added now, &"slots" when it does not fit the
## remaining slots, &"ingredients" when an ingredient is short after reservations.
## Slots are checked first.
func block_reason(recipe: RecipeData) -> StringName:
	if recipe == null:
		return BLOCK_INGREDIENTS
	if recipe.slot_cost > remaining_slots():
		return BLOCK_SLOTS
	var reserved: Dictionary[StringName, int] = reserved_ingredients()
	var need: Dictionary[StringName, int] = GameState.amounts_to_bundle(recipe.ingredients)
	for id: StringName in need:
		if _inventory.get(id, 0) - reserved.get(id, 0) < need[id]:
			return BLOCK_INGREDIENTS
	return BLOCK_NONE


func can_add(recipe: RecipeData) -> bool:
	return block_reason(recipe) == BLOCK_NONE


## Adds one batch of [param recipe] if it fits; returns false and changes nothing otherwise.
func add(recipe: RecipeData) -> bool:
	if not can_add(recipe):
		return false
	_batches.append(recipe)
	changed.emit()
	return true


## Removes the batch at [param index] (plan order); out of range does nothing.
func remove_at(index: int) -> void:
	if index < 0 or index >= _batches.size():
		return
	_batches.remove_at(index)
	changed.emit()


## Removes every batch.
func clear() -> void:
	if _batches.is_empty():
		return
	_batches.clear()
	changed.emit()


## True when at least one known recipe could still be added (same check as
## [method can_add]); drives the "bake more?" confirm popup (SDD 16.3).
func could_add_more() -> bool:
	for recipe: RecipeData in _recipes:
		if can_add(recipe):
			return true
	return false


## A snapshot of the current plan.
func plan() -> ShiftPlan:
	return ShiftPlan.new(_batches)
