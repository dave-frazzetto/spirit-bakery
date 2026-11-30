class_name SequenceEntryView
extends PanelContainer
## One entry of the sequence column: cost (or an enemy marker), name and rules text.
## Enemy entries are tinted red. Shown overlapping in a stack, so the header stays readable.

@onready var _cost_label: Label = %CostLabel
@onready var _name_label: Label = %NameLabel
@onready var _rules_label: Label = %RulesLabel

var entry: SequenceEntry
var _style: StyleBoxFlat


func _ready() -> void:
	_style = StyleBoxFlat.new()
	_style.set_border_width_all(3)
	_style.set_corner_radius_all(8)
	_style.set_content_margin_all(6)
	add_theme_stylebox_override(&"panel", _style)
	_refresh()


func bind(sequence_entry: SequenceEntry) -> void:
	entry = sequence_entry
	if is_node_ready():
		_refresh()


func _refresh() -> void:
	if entry == null:
		return
	var enemy: bool = entry.is_enemy()
	_cost_label.text = "E" if enemy else str(entry.cost)
	_name_label.text = entry.display_name()
	_rules_label.text = entry.rules_text()
	tooltip_text = "%s: %s" % [entry.display_name(), entry.rules_text()]
	_style.bg_color = Color(0.32, 0.14, 0.16) if enemy else Color(0.15, 0.2, 0.32)
	_style.border_color = Color(0.85, 0.4, 0.4) if enemy else Color(0.45, 0.65, 1.0)


## Lights the entry up while it resolves.
func set_active(active: bool) -> void:
	if _style == null:
		return
	_style.border_color = Color(1, 0.95, 0.5) if active else (Color(0.85, 0.4, 0.4) if entry != null and entry.is_enemy() else Color(0.45, 0.65, 1.0))
	_style.set_border_width_all(6 if active else 3)
