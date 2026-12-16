class_name YieldRow
extends HBoxContainer
## One pastry line of the results screen (Night Shift SDD 14.2): the pastry icon, its name (and "xN" batches), the
## base pastries, the grade bonus "+N" in the bonus colour, the "+N" from bakery upgrades
## ([member YieldLine.upgrade_bonus]) in [member upgrade_color], "=" and the total. The screen's legend explains
## the two "+N". [method show_count] drives the count-up of the reveal: the grade bonus first, then the upgrade
## pastries.

## Colour of the pastries added by bakery upgrades (Stand Mixer, Second Oven).
@export var upgrade_color: Color = Color(0.6, 0.85, 1.0)
## Tooltip of the grade bonus; {grade} is the grade name.
@export var bonus_tooltip_format: String = "Bonus pastries for a {grade} shift"
## Tooltip of the upgrade pastries.
@export var upgrade_tooltip: String = "Pastries from your bakery upgrades"

@onready var _icon: ItemIcon = %Icon
@onready var _name: Label = %Name
@onready var _base: Label = %Base
@onready var _bonus: Label = %Bonus
@onready var _upgrade: Label = %Upgrade
@onready var _total: Label = %Total

var line: YieldLine
var _shown_total: int = 0


## [param grade_name] names the grade in the bonus tooltip.
func setup(p_line: YieldLine, bonus_color: Color, grade_name: String = "") -> void:
	line = p_line
	_icon.set_item(line.recipe)
	_name.text = line.recipe.display_name + (" x%d" % line.batches if line.batches > 1 else "")
	_base.text = str(line.base)
	var bonus_settings: LabelSettings = _bonus.label_settings.duplicate()
	bonus_settings.font_color = bonus_color
	_bonus.label_settings = bonus_settings
	_bonus.visible = line.bonus > 0
	_bonus.tooltip_text = bonus_tooltip_format.format({"grade": grade_name})
	var upgrade_settings: LabelSettings = _upgrade.label_settings.duplicate()
	upgrade_settings.font_color = upgrade_color
	_upgrade.label_settings = upgrade_settings
	_upgrade.visible = line.upgrade_bonus > 0
	_upgrade.tooltip_text = upgrade_tooltip
	show_count(line.base)


## Shows the total counted up to [param value] (base .. total); the grade bonus so far shows in gold, then the
## upgrade pastries in [member upgrade_color].
func show_count(value: int) -> void:
	var bonus: int = clampi(value - line.base, 0, line.bonus)
	var upgrade: int = clampi(value - line.base - line.bonus, 0, line.upgrade_bonus)
	_bonus.text = "+%d" % bonus
	_upgrade.text = "+%d" % upgrade
	_shown_total = line.base + bonus + upgrade
	_total.text = str(_shown_total)


func show_final() -> void:
	show_count(line.total())


func shown_total() -> int:
	return _shown_total
