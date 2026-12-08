class_name YieldRow
extends HBoxContainer
## One pastry line of the results screen (Night Shift SDD 14.2): icon, name, base, +bonus in the bonus colour,
## +upgrade pastries (bakery upgrades, [member YieldLine.upgrade_bonus]) in [member upgrade_color] and the total.
## [method show_count] drives the count-up of the reveal: the grade bonus first, then the upgrade pastries.

## Colour of the pastries added by bakery upgrades (Stand Mixer, Second Oven).
@export var upgrade_color: Color = Color(0.6, 0.85, 1.0)

@onready var _icon: ArtView = %Icon
@onready var _name: Label = %Name
@onready var _base: Label = %Base
@onready var _bonus: Label = %Bonus
@onready var _upgrade: Label = %Upgrade
@onready var _total: Label = %Total

var line: YieldLine


func setup(p_line: YieldLine, bonus_color: Color) -> void:
	line = p_line
	var recipe: RecipeData = line.recipe
	_icon.texture = recipe.icon
	_icon.color = recipe.placeholder_color
	_icon.label_text = recipe.display_name.left(1)
	var batches: String = " x%d" % line.batches if line.batches > 1 else ""
	_name.text = recipe.display_name + batches
	_base.text = str(line.base)
	var bonus_settings: LabelSettings = _bonus.label_settings.duplicate()
	bonus_settings.font_color = bonus_color
	_bonus.label_settings = bonus_settings
	var upgrade_settings: LabelSettings = _upgrade.label_settings.duplicate()
	upgrade_settings.font_color = upgrade_color
	_upgrade.label_settings = upgrade_settings
	_upgrade.visible = line.upgrade_bonus > 0
	_upgrade.tooltip_text = "Pastries from your bakery upgrades"
	show_count(line.base)


## Shows the total counted up to [param value] (base .. total); the grade bonus so far shows in gold, then the
## upgrade pastries in [member upgrade_color].
func show_count(value: int) -> void:
	var bonus: int = clampi(value - line.base, 0, line.bonus)
	var upgrade: int = clampi(value - line.base - line.bonus, 0, line.upgrade_bonus)
	_bonus.text = "+%d" % bonus if line.bonus > 0 else ""
	_upgrade.text = "+%d" % upgrade
	_total.text = str(line.base + bonus + upgrade)


func show_final() -> void:
	show_count(line.total())


func shown_total() -> int:
	return int(_total.text)
