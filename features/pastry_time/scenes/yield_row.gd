class_name YieldRow
extends HBoxContainer
## One pastry line of the results screen (SDD 14, "Results screen"): one plan slot. The pastry icon (name in its
## tooltip; a jinxed slot's icon wears the jinxed wisp), "Baked" or "Jinxed", the slot's pastries, the "+N" from bakery
## upgrades ([member YieldLine.upgrade_bonus]) in [member upgrade_colour], "=" and the total. [method show_count] drives
## the count-up of the reveal.

## Palette colour of the pastries added by bakery upgrades (Stand Mixer).
@export var upgrade_colour: String = "Obi blue light"
@export var baked_text: String = "Baked"
@export var jinxed_text: String = "Jinxed"
@export var baked_colour: String = "Moonlight yellow base"
@export var jinxed_colour: String = "Parasite red light"
## Tooltip of the upgrade pastries.
@export var upgrade_tooltip: String = "Pastries from your bakery upgrades"

@onready var _icon: ItemIcon = %Icon
@onready var _name: Label = %Name
@onready var _base: Label = %Base
@onready var _upgrade: Label = %Upgrade
@onready var _total: Label = %Total

var line: YieldLine
var _shown_total: int = 0


func setup(p_line: YieldLine) -> void:
	line = p_line
	_icon.jinxed = line.is_jinxed()
	_icon.set_item(line.recipe)
	_name.text = jinxed_text if line.is_jinxed() else baked_text
	_name.add_theme_color_override(&"font_color", PixelBatch.colour(jinxed_colour if line.is_jinxed() else baked_colour))
	_base.text = str(line.base)
	_upgrade.add_theme_color_override(&"font_color", PixelBatch.colour(upgrade_colour))
	_upgrade.visible = line.upgrade_bonus > 0
	# With nothing added by upgrades the row is just its total: no "3 = 3".
	_base.visible = line.upgrade_bonus > 0
	($Equals as Label).visible = line.upgrade_bonus > 0
	_upgrade.tooltip_text = upgrade_tooltip
	show_count(line.base)


## Shows the total counted up to [param value] (base .. total), the upgrade pastries in [member upgrade_colour].
func show_count(value: int) -> void:
	var upgrade: int = clampi(value - line.base, 0, line.upgrade_bonus)
	_upgrade.text = "+%d" % upgrade
	_shown_total = line.base + upgrade
	_total.text = str(_shown_total)


func show_final() -> void:
	show_count(line.total())


func shown_total() -> int:
	return _shown_total
