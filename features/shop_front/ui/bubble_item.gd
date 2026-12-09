class_name BubbleItem
extends HBoxContainer
## One thing a cafe guest asks for, inside its [GuestBubble]: the item's icon (an [ArtView]: the recipe's texture,
## else its placeholder colour, the same source as the counter tray), its name and its own [PatienceClock].

@onready var _icon: ArtView = %Icon
@onready var _name: Label = %ItemName
@onready var _clock: PatienceClock = %Clock


## Shows the item: [param texture] (null for the placeholder block), [param color] and [param item_name].
func setup(texture: Texture2D, color: Color, item_name: String) -> void:
	if not is_node_ready():
		await ready
	_icon.texture = texture
	_icon.color = color
	_name.text = item_name


## The clock: [param ratio] of patience left and the [enum PatienceClock.Mark] (clock, served check, failed cross).
func set_patience(ratio: float, mark: PatienceClock.Mark) -> void:
	if not is_node_ready():
		return
	_clock.ratio = ratio
	_clock.mark = mark


func item_name() -> String:
	return _name.text


func clock() -> PatienceClock:
	return _clock
