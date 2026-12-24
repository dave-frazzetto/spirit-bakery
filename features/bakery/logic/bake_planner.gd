class_name BakePlanner
extends RefCounted
## Tonight's bake plan while the player builds it (PRD bake-plan-slots, ADR the-bake-plan-is-recipe-slots-with-counts):
## a fixed number of recipe slots (3, the Second Oven adds one; [method DayCycle.plan_slots]), each empty or one recipe
## with a pastry count. One plus is one pastry and takes the recipe's ingredients once; plus is refused when the
## pantry cannot cover one more, minus at 1 empties the slot, and a recipe sits in one slot at most. Slots keep their
## places (emptying one never moves the others). The planning screen only reads it and sends requests, so double click,
## drag, plus and minus share one code path. Ingredients are only reserved here; nothing in GameState changes.

## Emitted after any change of the plan.
signal changed()

## Why a pastry of a recipe cannot be added (empty when it can).
const BLOCK_NONE: StringName = &""
const BLOCK_SLOTS: StringName = &"slots"
const BLOCK_INGREDIENTS: StringName = &"ingredients"

var _recipes: Array[RecipeData] = []
var _inventory: Dictionary[StringName, int] = {}
var _slots: Array[PlanSlot] = []


## [param inventory] maps ingredient id to count (for example GameState.ingredients); it is copied, so later changes
## to it do not affect the planner.
func _init(recipes: Array[RecipeData] = [], inventory: Dictionary = {}, slot_count: int = 3) -> void:
	_recipes = recipes.duplicate()
	for id: Variant in inventory:
		_inventory[StringName(id)] = int(inventory[id])
	for i: int in maxi(slot_count, 0):
		_slots.append(PlanSlot.new())


## Every recipe that may be planned, in list order.
func recipes() -> Array[RecipeData]:
	return _recipes.duplicate()


func slot_count() -> int:
	return _slots.size()


## The slot at [param index] (a copy; empty out of range).
func slot(index: int) -> PlanSlot:
	if index < 0 or index >= _slots.size():
		return PlanSlot.new()
	return _slots[index].copy()


## Index of the slot holding [param recipe], or -1.
func slot_of(recipe: RecipeData) -> int:
	for i: int in _slots.size():
		if not _slots[i].is_empty() and _slots[i].recipe == recipe:
			return i
	return -1


## Index of the first empty slot, or -1 when every slot is filled.
func first_free_slot() -> int:
	for i: int in _slots.size():
		if _slots[i].is_empty():
			return i
	return -1


func filled_slots() -> int:
	var filled: int = 0
	for s: PlanSlot in _slots:
		if not s.is_empty():
			filled += 1
	return filled


func is_empty() -> bool:
	return filled_slots() == 0


## Pastries planned over every slot.
func total_pastries() -> int:
	return plan().total_pastries()


## Obols the planned pastries are worth.
func total_worth() -> int:
	return plan().worth()


## Ingredient id -> amount reserved by the current plan.
func reserved_ingredients() -> Dictionary[StringName, int]:
	return plan().reserved_ingredients()


## How many of [param id] are left after the current plan's reservations.
func remaining_ingredient(id: StringName) -> int:
	return _inventory.get(id, 0) - reserved_ingredients().get(id, 0)


## How many more pastries of [param recipe] the pantry left after the plan covers (slots aside).
func makeable(recipe: RecipeData) -> int:
	if recipe == null:
		return 0
	var need: Dictionary[StringName, int] = GameState.amounts_to_bundle(recipe.ingredients)
	var reserved: Dictionary[StringName, int] = reserved_ingredients()
	var best: int = -1
	for id: StringName in need:
		if need[id] <= 0:
			continue
		var can: int = floori(float(maxi(_inventory.get(id, 0) - reserved.get(id, 0), 0)) / float(need[id]))
		best = can if best < 0 else mini(best, can)
	return maxi(best, 0)


## The ingredient ids of [param recipe] the pantry left after the plan cannot cover for one more pastry.
func short_ingredients(recipe: RecipeData) -> Array[StringName]:
	var out: Array[StringName] = []
	if recipe == null:
		return out
	var need: Dictionary[StringName, int] = GameState.amounts_to_bundle(recipe.ingredients)
	var reserved: Dictionary[StringName, int] = reserved_ingredients()
	for id: StringName in need:
		if _inventory.get(id, 0) - reserved.get(id, 0) < need[id]:
			out.append(id)
	return out


## &"" when one more pastry of [param recipe] can be planned, &"ingredients" when the pantry cannot cover it,
## &"slots" when the recipe is in no slot and every slot is filled. Ingredients are checked first.
func block_reason(recipe: RecipeData) -> StringName:
	if recipe == null or makeable(recipe) <= 0:
		return BLOCK_INGREDIENTS
	if slot_of(recipe) < 0 and first_free_slot() < 0:
		return BLOCK_SLOTS
	return BLOCK_NONE


func can_add(recipe: RecipeData) -> bool:
	return block_reason(recipe) == BLOCK_NONE


## One more pastry of [param recipe]: its slot's count goes up, or it takes slot [param at] when that one is empty,
## else the first empty slot. False and nothing changes when it cannot be planned.
func add(recipe: RecipeData, at: int = -1) -> bool:
	if not can_add(recipe):
		return false
	var index: int = slot_of(recipe)
	if index >= 0:
		_slots[index].count += 1
	else:
		index = at if at >= 0 and at < _slots.size() and _slots[at].is_empty() else first_free_slot()
		_slots[index] = PlanSlot.new(recipe, 1)
	changed.emit()
	return true


## True when slot [param index] holds a recipe the pantry covers one more pastry of.
func can_plus(index: int) -> bool:
	return index >= 0 and index < _slots.size() and not _slots[index].is_empty() \
			and makeable(_slots[index].recipe) > 0


## The plus of slot [param index]. False when refused.
func plus(index: int) -> bool:
	if not can_plus(index):
		return false
	_slots[index].count += 1
	changed.emit()
	return true


## The minus of slot [param index]: one pastry less; at 1 the slot empties.
func minus(index: int) -> void:
	if index < 0 or index >= _slots.size() or _slots[index].is_empty():
		return
	_slots[index].count -= 1
	if _slots[index].count <= 0:
		_slots[index] = PlanSlot.new()
	changed.emit()


## Empties slot [param index] (a slot dragged out of the plan).
func clear_slot(index: int) -> void:
	if index < 0 or index >= _slots.size() or _slots[index].is_empty():
		return
	_slots[index] = PlanSlot.new()
	changed.emit()


## Empties every slot.
func clear() -> void:
	if is_empty():
		return
	for i: int in _slots.size():
		_slots[i] = PlanSlot.new()
	changed.emit()


## A snapshot of the current plan (the filled slots).
func plan() -> ShiftPlan:
	return ShiftPlan.new(_slots)
