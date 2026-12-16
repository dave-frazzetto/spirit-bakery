class_name PlanLine
extends PanelContainer
## One batch in the shift plan box (Night Shift SDD 11.2), a line of tonight's incantation (PRD spell-book-planning
## FR-4): recipe icon (name in its tooltip), the slot cost as a mini night clock and an X button. X, or dragging the line out of the plan
## box, asks the panel to remove the batch; the line itself changes nothing.

## Emitted when the X button is pressed.
signal remove_requested(index: int)

## Drag payload kind for a batch dragged out of the plan.
const DRAG_KIND := &"batch"

var recipe: RecipeData
## Position of this batch in the plan.
var index: int = -1

@onready var _icon: ItemIcon = %Icon
var _clock_total: int = 8

@onready var _clock: NightClock = %MiniClock
@onready var _remove_button: Button = %RemoveButton


func _ready() -> void:
	_remove_button.pressed.connect(func() -> void: remove_requested.emit(index))
	_apply()


## Shows batch [param batch_index] of [param batch_recipe] on a mini clock of [param total_slots].
func setup(batch_recipe: RecipeData, batch_index: int, total_slots: int) -> void:
	recipe = batch_recipe
	index = batch_index
	_clock_total = total_slots
	if is_node_ready():
		_apply()


func _apply() -> void:
	if recipe == null:
		return
	_icon.set_item(recipe)
	_clock.set_slots(recipe.slot_cost, _clock_total)


func _get_drag_data(_at_position: Vector2) -> Variant:
	if recipe == null:
		return null
	var preview: ItemIcon = (load("res://core/ui/item_icon.tscn") as PackedScene).instantiate() as ItemIcon
	preview.icon_size = ItemIcon.IconSize.SMALL
	preview.set_item(recipe)
	preview.modulate.a = 0.85
	set_drag_preview(preview)
	return {&"kind": DRAG_KIND, &"index": index}
