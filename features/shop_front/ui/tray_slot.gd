class_name TraySlot
extends Button
## One pastry on the counter tray (PRD cafe-and-popularity FR-18): its icon (an [ArtView], the same source as the
## guests' bubbles), name and how many are on the counter. Pressing it picks one up (the [CounterTray] reports it).

## The pastry this slot shows.
var recipe_id: StringName = &""

@onready var _icon: ItemIcon = %Icon
@onready var _detail: Label = %Detail


## Shows [param count] of [param item] (a [RecipeData] or [DrinkData]; a negative count hides the badge) for the
## pastry [param id]. The name is the tooltip.
func setup(id: StringName, item: Resource, count: int) -> void:
	recipe_id = id
	if not is_node_ready():
		await ready
	_icon.set_item(item, count)
	tooltip_text = _icon.tip_text()


func item_name() -> String:
	return _icon.display_name() if is_node_ready() else ""


## A small line under the icon, "" hides it (the espresso ticket rail shows the guest there).
func set_detail(text: String) -> void:
	if not is_node_ready():
		await ready
	_detail.text = text
	_detail.visible = not text.is_empty()


## Touch mode's hover: a long press shows the name in a bubble.
func touch_long_pressed(at: Vector2) -> bool:
	return _icon.touch_long_pressed(at)
