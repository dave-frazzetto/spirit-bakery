class_name YieldRow
extends HBoxContainer
## One pastry line of the results screen (PRD pastry-time-timing-bar): one plan slot. The pastry icon (name in its
## tooltip; a jinxed slot's icon wears the jinxed wisp), the zone its bar landed on ("Perfect", "Good", "Normal",
## "Jinxed" in the bar's colours), the base pastries, the bonus "+N" in the bonus colour, the "+N" from bakery upgrades
## ([member YieldLine.upgrade_bonus]) in [member upgrade_color], "=" and the total. The screen's legend explains
## the two "+N". [method show_count] drives the count-up of the reveal: the zone bonus first, then the upgrade
## pastries.

## Colour of the pastries added by bakery upgrades (Stand Mixer).
@export var upgrade_color: Color = Color(0.6, 0.85, 1.0)
## Tooltip of the bonus; {zone} is the zone name.
@export var bonus_tooltip_format: String = "Bonus pastries for a {zone} bar"
@export var normal_zone_color: Color = Color(0.86, 0.84, 0.95)
@export var good_zone_color: Color = Color(0.6, 0.9, 0.6)
@export var perfect_zone_color: Color = Color(1.0, 0.85, 0.35)
@export var jinxed_zone_color: Color = Color(1.0, 0.4, 0.42)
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


func setup(p_line: YieldLine, bonus_color: Color) -> void:
	line = p_line
	_icon.jinxed = line.is_jinxed()
	_icon.set_item(line.recipe)
	var zone_name: String = TimingBarData.zone_name(line.zone)
	_name.text = zone_name
	_name.add_theme_color_override(&"font_color", _zone_color(line.zone))
	_base.text = str(line.base)
	_bonus.add_theme_color_override(&"font_color", bonus_color)
	# Kept in the row (only hidden) so every row's numbers line up.
	_bonus.self_modulate.a = 1.0 if line.bonus > 0 else 0.0
	_bonus.tooltip_text = bonus_tooltip_format.format({"zone": zone_name})
	_upgrade.add_theme_color_override(&"font_color", upgrade_color)
	_upgrade.visible = line.upgrade_bonus > 0
	_upgrade.tooltip_text = upgrade_tooltip
	show_count(line.base)


## Shows the total counted up to [param value] (base .. total); the zone bonus so far shows in gold, then the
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


func _zone_color(zone: TimingBarData.Zone) -> Color:
	match zone:
		TimingBarData.Zone.GOOD:
			return good_zone_color
		TimingBarData.Zone.PERFECT:
			return perfect_zone_color
		TimingBarData.Zone.JINXED:
			return jinxed_zone_color
	return normal_zone_color
