class_name BubbleItem
extends HBoxContainer
## One thing a cafe guest asks for, inside its [GuestBubble]: the item's [ItemIcon] (its name is the tooltip) and its
## own [PatienceClock].

@onready var _icon: ItemIcon = %Icon
@onready var _clock: PatienceClock = %Clock


## Shows [param item] (a [RecipeData] or [DrinkData]).
func setup(item: Resource) -> void:
	if not is_node_ready():
		await ready
	_icon.set_item(item)


## The clock: [param ratio] of patience left and the [enum PatienceClock.Mark] (clock, served check, failed cross).
func set_patience(ratio: float, mark: PatienceClock.Mark) -> void:
	if not is_node_ready():
		return
	_clock.ratio = ratio
	_clock.mark = mark


## Shows the item as sold out: greyed, "x0".
func set_sold_out() -> void:
	_icon.set_item(_icon.item, 0)
	_icon.modulate = Color(0.6, 0.6, 0.6)


func item_name() -> String:
	return _icon.display_name() if is_node_ready() else ""


func clock() -> PatienceClock:
	return _clock
