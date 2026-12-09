class_name TraySlot
extends Button
## One pastry on the counter tray (PRD cafe-and-popularity FR-18): its icon (an [ArtView], the same source as the
## guests' bubbles), name and how many are on the counter. Pressing it picks one up (the [CounterTray] reports it).

## The pastry this slot shows.
var recipe_id: StringName = &""

@onready var _icon: ArtView = %Icon
@onready var _name: Label = %SlotName
@onready var _count: Label = %Count


## Shows [param count] of the pastry [param id]: [param texture] (null for the placeholder), [param color], name.
func setup(id: StringName, texture: Texture2D, color: Color, item_name: String, count: int) -> void:
	recipe_id = id
	if not is_node_ready():
		await ready
	_icon.texture = texture
	_icon.color = color
	_name.text = item_name
	_count.text = "x %d" % count


func item_name() -> String:
	return _name.text


## Replaces the count line with [param text] (the espresso ticket rail shows the guest there).
func set_detail(text: String) -> void:
	if not is_node_ready():
		await ready
	_count.text = text
