class_name SequenceEntryView
extends PanelContainer
## One entry of the sequence column: cost (or an enemy marker), name and rules text.
## Enemy entries are tinted red, player entries take their card's colours from what it does
## ([method CardKindPalette.colors_of]: one, or two blended left to right). Shown overlapping in a stack, so the header stays readable.

@onready var _cost_label: Label = %CostLabel
@onready var _name_label: Label = %NameLabel
@onready var _rules_label: Label = %RulesLabel

var entry: SequenceEntry
## Border, corners and margins; the body is drawn in [method _draw] ([CardFill]).
var _style: StyleBoxFlat
var _body_colors: Array[Color] = []


func _ready() -> void:
	_style = StyleBoxFlat.new()
	_style.set_border_width_all(3)
	_style.set_corner_radius_all(8)
	_style.set_content_margin_all(6)
	_style.draw_center = false
	var frame := StyleBoxEmpty.new()
	frame.set_content_margin_all(6)
	add_theme_stylebox_override(&"panel", frame)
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
	_body_colors = [Color(0.32, 0.14, 0.16)] if enemy else CardKindPalette.get_default().body_colors_of(entry.card)
	_style.border_color = _idle_border()
	queue_redraw()


func _draw() -> void:
	if _style == null:
		return
	var rect := Rect2(Vector2.ZERO, size)
	CardFill.draw(self, rect, _body_colors, _style.corner_radius_top_left, CardKindPalette.get_default().blend_width)
	draw_style_box(_style, rect)


## Lights the entry up while it resolves.
func set_active(active: bool) -> void:
	if _style == null:
		return
	_style.border_color = Color(1, 0.95, 0.5) if active else _idle_border()
	_style.set_border_width_all(6 if active else 3)
	queue_redraw()


func _idle_border() -> Color:
	if entry == null or entry.is_enemy():
		return Color(0.85, 0.4, 0.4)
	return CardKindPalette.get_default().colors_of(entry.card)[0]
