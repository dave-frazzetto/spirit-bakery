class_name CombatDropZone
extends PanelContainer
## A place a dragged hand card can be dropped (the mana pool, which sacrifices it, and the sequence column). While a card hovers
## over it the scene shows a hint (what will happen) and the zone border takes the hint colour.

@export var zone_title: String = "Zone":
	set(value):
		zone_title = value
		if is_node_ready():
			_title_label.text = value
## Text shown while nothing is dragged over the zone.
@export var idle_hint: String = ""

@onready var _title_label: Label = %TitleLabel
@onready var _hint_label: Label = %HintLabel

var _style: StyleBoxFlat
var _idle_border: Color = Color(0.45, 0.4, 0.55)


func _ready() -> void:
	_style = StyleBoxFlat.new()
	_style.bg_color = Color(0.14, 0.12, 0.18, 0.92)
	_style.set_border_width_all(3)
	_style.set_corner_radius_all(10)
	_style.set_content_margin_all(8)
	add_theme_stylebox_override(&"panel", _style)
	_title_label.text = zone_title
	clear_hint()


## Highlights the zone with [param text] in [param color] (a card is hovering over it).
func set_hint(text: String, color: Color) -> void:
	_hint_label.text = text
	_hint_label.add_theme_color_override(&"font_color", color)
	_style.border_color = color
	_style.set_border_width_all(6)
	_style.bg_color = color.darkened(0.8)


func clear_hint() -> void:
	_hint_label.text = idle_hint
	_hint_label.remove_theme_color_override(&"font_color")
	_style.border_color = _idle_border
	_style.set_border_width_all(3)
	_style.bg_color = Color(0.14, 0.12, 0.18, 0.92)


## The hint text currently shown (tests read this).
func get_hint() -> String:
	return _hint_label.text
