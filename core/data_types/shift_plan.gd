class_name ShiftPlan
extends RefCounted
## Tonight's bake plan (PRD bake-plan-slots, ADR the-bake-plan-is-recipe-slots-with-counts): the filled recipe slots,
## each a recipe and a pastry count. Built by [BakePlanner], handed to the Pastry Time scene through
## [code]GameState.pending_shift[/code]. Its ingredients stay in the pantry until [NightShift] applies the finished
## shift.

## The filled slots, in slot order (copies; a recipe appears at most once).
var slots: Array[PlanSlot] = []


## [param initial] may hold empty slots: they are left out.
func _init(initial: Array[PlanSlot] = []) -> void:
	for slot: PlanSlot in initial:
		if slot != null and not slot.is_empty():
			slots.append(slot.copy())


## A plan of one slot of [param count] [param recipe] (fallbacks and tests).
static func of(recipe: RecipeData, count: int) -> ShiftPlan:
	var initial: Array[PlanSlot] = [PlanSlot.new(recipe, count)]
	return ShiftPlan.new(initial)


## Ingredient id -> amount needed by every planned pastry together.
func reserved_ingredients() -> Dictionary[StringName, int]:
	var total: Dictionary[StringName, int] = {}
	for slot: PlanSlot in slots:
		var need: Dictionary[StringName, int] = GameState.amounts_to_bundle(slot.recipe.ingredients)
		for id: StringName in need:
			total[id] = total.get(id, 0) + need[id] * slot.count
	return total


## Pastries planned over every slot.
func total_pastries() -> int:
	var total: int = 0
	for slot: PlanSlot in slots:
		total += slot.count
	return total


## Obols the planned pastries are worth at their recipes' prices.
func worth() -> int:
	var total: int = 0
	for slot: PlanSlot in slots:
		total += slot.worth()
	return total


func is_empty() -> bool:
	return slots.is_empty()
