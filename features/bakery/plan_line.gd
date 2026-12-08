class_name PlanLine
extends PanelContainer
## One batch in the shift plan box (Night Shift SDD 11.2), a line of tonight's incantation (PRD spell-book-planning
## FR-4): recipe icon, name, the slot cost as a mini night clock and an X button. X, or dragging the line out of the plan
## box, asks the panel to remove the batch; the line itself changes nothing.

## Emitted when the X button is pressed.
signal remove_requested(index: int)

## Drag payload kind for a batch dragged out of the plan.
const DRAG_KIND := &"batch"

var recipe: RecipeData
## Position of this batch in the plan.
var index: int = -1

@onready var _icon: ArtView = %Icon
@onready var _name_label: Label = %NameLabel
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
	_icon.color = recipe.placeholder_color
	_icon.texture = recipe.icon
	_icon.label_text = ""
	_name_label.text = recipe.display_name
	_clock.set_slots(recipe.slot_cost, _clock_total)


func _get_drag_data(_at_position: Vector2) -> Variant:
	if recipe == null:
		return null
	var preview := PanelContainer.new()
	preview.add_theme_stylebox_override(&"panel", get_theme_stylebox(&"panel"))
	var label := Label.new()
	label.text = "  %s  " % recipe.display_name
	label.add_theme_font_override(&"font", get_theme_font(&"font", &"GrimoireSpellName"))
	label.add_theme_color_override(&"font_color", get_theme_color(&"font_color", &"GrimoireSpellName"))
	label.add_theme_font_size_override(&"font_size", 24)
	preview.add_child(label)
	preview.modulate.a = 0.85
	set_drag_preview(preview)
	return {&"kind": DRAG_KIND, &"index": index}
