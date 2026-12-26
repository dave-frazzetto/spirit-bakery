class_name SequenceEntryView
extends PanelContainer
## One entry of the sequence column: cost (or an enemy marker), name and rules text.
## Enemy entries are tinted red, player entries take their card's colours from what it does
## ([method CardKindPalette.colors_of]: one, or two solid halves). Shown overlapping in a stack, so the header stays readable.
## A spender shows a moon under its cost once its gate has resolved (PRD new-moonlight-meter FR-21): lit, or unlit with the
## whole entry dimmed. The scene sets it from the playback ([method set_gate]); it never changes afterwards.

## Brightness of an unlit spender's entry.
@export_range(0.2, 1.0) var unlit_dim: float = 0.55

const FEAR_GLYPH: Texture2D = preload("res://assets/art/ui/fear_glyph.png")
## The gate icon of a lit Fear spender.
@export var fear_lit_color: Color = Color8(195, 155, 240)

@onready var _cost_label: Label = %CostLabel
@onready var _name_label: Label = %NameLabel
@onready var _rules_label: Label = %RulesLabel
@onready var _gate_icon: MoonIcon = %GateIcon

var entry: SequenceEntry
## Border, corners and margins; the body is drawn in [method _draw] ([CardFill]).
var _style: StyleBoxFlat
var _body_colors: Array[Color] = []
var _gate: int = SequenceEntry.GATE_NONE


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
	CardFill.draw(self, rect, _body_colors, _style.corner_radius_top_left)
	draw_style_box(_style, rect)


## The entry's spend gate resolved: [constant SequenceEntry.GATE_LIT] or [constant SequenceEntry.GATE_UNLIT]
## ([constant SequenceEntry.GATE_NONE] hides the moon). With [param animate] a lit moon pops.
func set_gate(state: int, animate: bool = false) -> void:
	_gate = state
	_gate_icon.visible = state != SequenceEntry.GATE_NONE
	# A Fear spender shows Oni's ghost, in purple rather than moon gold.
	if entry != null and entry.card != null and entry.card.spend_gate() is SpendFearEffect:
		_gate_icon.glyph = FEAR_GLYPH
		_gate_icon.lit_color = fear_lit_color
		_gate_icon.halo_color = Color(fear_lit_color, 0.45)
	_gate_icon.state = MoonIcon.State.LIT if state == SequenceEntry.GATE_LIT else MoonIcon.State.UNLIT
	# The body and the text dim; the moon keeps its own colour so it stays readable.
	var dim: float = unlit_dim if state == SequenceEntry.GATE_UNLIT else 1.0
	var tint := Color(dim, dim, dim)
	self_modulate = tint
	for label: Label in [_cost_label, _name_label, _rules_label]:
		label.modulate = tint
	if animate and state == SequenceEntry.GATE_LIT:
		_gate_icon.pop.call_deferred()


## The gate shown (tests).
func get_gate() -> int:
	return _gate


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
