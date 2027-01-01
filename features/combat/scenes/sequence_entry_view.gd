class_name SequenceEntryView
extends PanelContainer
## One entry of the sequence column: cost (or an enemy marker), name and rules text.
## Enemy entries are tinted red, player entries take their card's colours from what it does
## ([method CardKindPalette.colors_of]: one, or two solid halves). Shown overlapping in a stack, so the header stays readable.
## A spender shows a moon under its cost once its gate has resolved (PRD new-moonlight-meter FR-21): lit, or unlit with the
## whole entry dimmed. The scene sets it from the playback ([method set_gate]); it never changes afterwards.
## A card of a school with a [CardPageLook] (Dreams) is a strip of its white page instead: a ribbon with the cost and the
## kind's symbol, the name in ink, the rules on blue. Its spender's crescent itself tells the gate: white, then yellow
## when paid or a pale outline when not.

## Brightness of an unlit spender's entry.
@export_range(0.2, 1.0) var unlit_dim: float = 0.55

const FEAR_GLYPH: Texture2D = preload("res://assets/art/ui/fear_glyph.png")
## The gate icon of a lit Fear spender.
@export var fear_lit_color: Color = Color8(195, 155, 240)

@onready var _cost_label: Label = %CostLabel
@onready var _name_label: Label = %NameLabel
@onready var _rules_label: Label = %RulesLabel
@onready var _gate_icon: MoonIcon = %GateIcon
@onready var _kind_icon: TextureRect = %KindIcon
@onready var _box: HBoxContainer = $HBox
@onready var _texts: VBoxContainer = $HBox/VBox

## The strip of a spell page: pixels are this big; the ribbon's place and how far the panel reaches left of
## and above the rules.
const PIXEL := 2.0
const RIBBON_X := 4.0
const RIBBON_WIDTH := 42.0
const PANEL_GROW := Vector2(6, 2)

var entry: SequenceEntry
## Border, corners and margins; the body is drawn in [method _draw] ([CardFill]).
var _style: StyleBoxFlat
var _body_colors: Array[Color] = []
var _gate: int = SequenceEntry.GATE_NONE
## The spell page look of the entry's card, null for a coloured box (enemies, Oni).
var _page: CardPageLook
var _active: bool = false


func _ready() -> void:
	_style = StyleBoxFlat.new()
	_style.set_border_width_all(3)
	_style.set_corner_radius_all(8)
	_style.set_content_margin_all(6)
	_style.draw_center = false
	var frame := StyleBoxEmpty.new()
	frame.set_content_margin_all(6)
	add_theme_stylebox_override(&"panel", frame)
	_rules_label.item_rect_changed.connect(queue_redraw)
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
	_page = CardFaceLook.get_default().page_of(entry.card) if not enemy else null
	_kind_icon.visible = _page != null
	if _page != null:
		_refresh_page()
		return
	_body_colors = [Color(0.32, 0.14, 0.16)] if enemy else CardKindPalette.get_default().body_colors_of(entry.card)
	_style.border_color = _idle_border()
	queue_redraw()


func _refresh_page() -> void:
	var role: CardKindPalette.Role = CardKindPalette.role_of(entry.card)
	tooltip_text = "%s\n%s" % [CardKindPalette.get_default().name_of_role(role), tooltip_text]
	_kind_icon.texture = CardKindSymbols.get_default().symbol_of(role)
	_cost_label.theme_type_variation = TextStyle.label_type(TextStyle.Role.BUTTON, TextStyle.Face.BOLD)
	_cost_label.add_theme_color_override(&"font_color", _page.cost_color)
	_name_label.add_theme_color_override(&"font_color", _page.name_color)
	_rules_label.add_theme_color_override(&"font_color", _page.rules_color)
	# Room for the ribbon, and for the panel round the rules.
	_box.add_theme_constant_override(&"separation", 14)
	_texts.add_theme_constant_override(&"separation", 4)
	_style.border_color = _page.small_edge
	queue_redraw()


## The strip of a spell page in pixels of [constant PIXEL]: outline, light edge, paper, ribbon, text panel.
func _draw_page() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	var edge: float = PIXEL * (3.0 if _active else 1.0)
	_draw_cut(rect, _page.small_outline)
	_draw_cut(rect.grow(-PIXEL), _style.border_color)
	draw_rect(rect.grow(-PIXEL - edge), _page.small_paper)
	_page.draw_ribbon(self, Rect2(RIBBON_X, RIBBON_X, RIBBON_WIDTH, size.y - 2.0 * RIBBON_X), CardKindPalette.role_of(entry.card))
	draw_rect(Rect2(RIBBON_X + RIBBON_WIDTH, RIBBON_X, PIXEL, size.y - 2.0 * RIBBON_X), _page.small_edge)
	var panel := Rect2(_box.position + _texts.position + _rules_label.position, _rules_label.size)
	panel = panel.grow_individual(PANEL_GROW.x, PANEL_GROW.y, 0.0, 0.0)
	draw_rect(panel, _page.small_frame)
	draw_rect(panel.grow(-PIXEL), _page.small_panel)


## A rectangle without its corner pixels.
func _draw_cut(rect: Rect2, color: Color) -> void:
	draw_rect(rect.grow_individual(-PIXEL, 0, -PIXEL, 0), color)
	draw_rect(rect.grow_individual(0, -PIXEL, 0, -PIXEL), color)


func _draw() -> void:
	if _style == null:
		return
	if _page != null:
		_draw_page()
		return
	var rect := Rect2(Vector2.ZERO, size)
	CardFill.draw(self, rect, _body_colors, _style.corner_radius_top_left)
	draw_style_box(_style, rect)


## The entry's spend gate resolved: [constant SequenceEntry.GATE_LIT] or [constant SequenceEntry.GATE_UNLIT]
## ([constant SequenceEntry.GATE_NONE] hides the moon). With [param animate] a lit moon pops.
func set_gate(state: int, animate: bool = false) -> void:
	_gate = state
	if _page != null:
		_set_page_gate(animate)
		return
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


## A spell page's crescent is its gate: filled and yellow when paid, a pale outline when not.
func _set_page_gate(animate: bool) -> void:
	if _gate == SequenceEntry.GATE_NONE:
		return
	var symbols: CardKindSymbols = CardKindSymbols.get_default()
	var paid: bool = _gate == SequenceEntry.GATE_LIT
	_kind_icon.texture = symbols.spender if paid else symbols.spender_unpaid
	_kind_icon.modulate = _page.spend_lit_color if paid else _page.spend_unlit_color
	if animate and paid:
		_kind_icon.pivot_offset = _kind_icon.custom_minimum_size * 0.5
		_kind_icon.scale = Vector2.ONE * 1.5
		create_tween().tween_property(_kind_icon, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The gate shown (tests).
func get_gate() -> int:
	return _gate


## Lights the entry up while it resolves.
func set_active(active: bool) -> void:
	if _style == null:
		return
	_active = active
	_style.border_color = Color(1, 0.95, 0.5) if active else _idle_border()
	_style.set_border_width_all(6 if active else 3)
	queue_redraw()


func _idle_border() -> Color:
	if entry == null or entry.is_enemy():
		return Color(0.85, 0.4, 0.4)
	if _page != null:
		return _page.small_edge
	return CardKindPalette.get_default().colors_of(entry.card)[0]
