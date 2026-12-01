class_name YieldRow
extends HBoxContainer
## One pastry line of the results screen (Night Shift SDD 14.2): icon, name, base, +bonus in the bonus colour and
## the total. [method show_count] drives the count-up of the reveal.

@onready var _icon: ArtView = %Icon
@onready var _name: Label = %Name
@onready var _base: Label = %Base
@onready var _bonus: Label = %Bonus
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
	show_count(line.base)


## Shows the total counted up to [param value] (base .. total); the bonus part so far shows in gold.
func show_count(value: int) -> void:
	var bonus: int = clampi(value - line.base, 0, line.bonus)
	_bonus.text = "+%d" % bonus if line.bonus > 0 else ""
	_total.text = str(line.base + bonus)


func show_final() -> void:
	show_count(line.total())


func shown_total() -> int:
	return int(_total.text)
