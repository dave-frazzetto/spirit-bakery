class_name PlanSlotView
extends PanelContainer
## One recipe slot of tonight's bake plan on the spell book's right page (PRD bake-plan-slots FR-1, FR-2): empty, it
## invites a recipe; filled, it shows the pastry icon and name, minus, the pastry count, plus and what the pastries
## are worth. A recipe dragged from the left page drops here; a filled slot dragged out of the plan empties. The view
## only reports; the panel asks the [BakePlanner].

## Emitted by the minus button.
signal minus_requested(index: int)
## Emitted by the plus button.
signal plus_requested(index: int)
## Emitted when a recipe from the left page is dropped on the slot.
signal recipe_dropped(recipe: RecipeData, index: int)

## Drag payload kind for a filled slot dragged out of the plan.
const DRAG_KIND := &"plan_slot"

## Panel style of an empty slot (the filled one is the theme's GrimoireBatch).
@export var empty_style: StyleBox
## Hint text of an empty slot, and of an empty slot in a cold (read-only) book.
@export var empty_text: String = "Drop a recipe here"
@export var locked_empty_text: String = ""
@export var touch_empty_text: String = "Tap a recipe, or drag it here"

## Position of the slot in the plan.
var index: int = -1
var slot: PlanSlot = PlanSlot.new()

@onready var _number: Label = %Number
@onready var _filled: Control = %Filled
@onready var _icon: ItemIcon = %Icon
@onready var _name: Label = %Name
@onready var _minus: Button = %MinusButton
@onready var _count: Label = %Count
@onready var _plus: Button = %PlusButton
@onready var _worth: Label = %WorthLabel
@onready var _empty_hint: Label = %EmptyHint


func _ready() -> void:
	_minus.pressed.connect(func() -> void: minus_requested.emit(index))
	_plus.pressed.connect(func() -> void: plus_requested.emit(index))
	_apply(false, false)


## Shows slot [param slot_index] holding [param plan_slot]; [param can_plus] enables plus, [param locked] hides both
## buttons (a cold cauldron).
func setup(slot_index: int, plan_slot: PlanSlot, can_plus: bool, locked: bool) -> void:
	index = slot_index
	slot = plan_slot if plan_slot != null else PlanSlot.new()
	if is_node_ready():
		_apply(can_plus, locked)


func is_empty() -> bool:
	return slot.is_empty()


func is_plus_enabled() -> bool:
	return not _plus.disabled and _plus.visible


func _apply(can_plus: bool, locked: bool) -> void:
	_number.text = str(index + 1)
	var empty: bool = slot.is_empty()
	_filled.visible = not empty
	_empty_hint.visible = empty
	if empty:
		_empty_hint.text = locked_empty_text if locked else (touch_empty_text if InputMode.is_touch() else empty_text)
		if empty_style != null:
			add_theme_stylebox_override(&"panel", empty_style)
		return
	remove_theme_stylebox_override(&"panel")
	_icon.set_item(slot.recipe)
	_name.text = slot.recipe.display_name
	_count.text = str(slot.count)
	_worth.text = str(slot.worth())
	_minus.visible = not locked
	_plus.visible = not locked
	_plus.disabled = not can_plus


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and (data as Dictionary).get(&"kind") == RecipeRow.DRAG_KIND


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	var recipe: RecipeData = (data as Dictionary).get(&"recipe") as RecipeData
	if recipe != null:
		recipe_dropped.emit(recipe, index)


func _get_drag_data(_at_position: Vector2) -> Variant:
	if slot.is_empty() or not _minus.visible:
		return null
	var preview: ItemIcon = (load("res://core/ui/item_icon.tscn") as PackedScene).instantiate() as ItemIcon
	preview.icon_size = ItemIcon.IconSize.SMALL
	preview.set_item(slot.recipe)
	preview.modulate.a = 0.85
	set_drag_preview(preview)
	return {&"kind": DRAG_KIND, &"index": index}
