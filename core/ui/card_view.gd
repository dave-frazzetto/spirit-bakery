@tool
class_name CardView
extends PanelContainer
## Displays a [CardData] as a placeholder card box: name, cost,
## art, rules text (SDD 11.3), and its kind name at the bottom; the body takes the card's colours from what it does
## ([method CardKindPalette.colors_of]). Shared by combat, dungeon perks and rewards.
## Reports clicks upward with signals; it never acts on the card itself.
## Hovering shows a [KeywordTooltip] beside the card explaining the keywords in its rules text ([KeywordGlossary]);
## a card carrying a spore ([method CardData.is_spored]) gets a parasite overlay and the Spores keyword.
## Touch mode ([InputMode]): no hover; a tap (on release) clicks, a second quick tap double clicks, a long press opens
## the [CardInspector] (never also a click), and a finger that slides off is a drag ([signal touch_drag_started]), not a
## click. The card passes the finger on to its parents so a scrolling list of cards still scrolls.

signal clicked(view: CardView)
signal double_clicked(view: CardView)
signal hovered_changed(view: CardView, is_hovered: bool)
## Touch mode: the finger pressed on the card and slid past the tap slop (a drag starts; no click follows).
signal touch_drag_started(view: CardView)

const SIZE := Vector2(252, 350)
const NAME_FONT_SIZE := 24
const NAME_FONT_MIN := 22
const TOOLTIP_SCENE: PackedScene = preload("res://core/ui/keyword_tooltip.tscn")

@export var card: CardData:
	set(value):
		card = value
		if is_node_ready():
			_refresh()
## Live numbers of the fight ([method CombatEngine.live_info]: Moonlight, living enemies, position). When not empty the
## rules text shows the live damage and the tooltip adds the formula. Set by the combat scene for hand cards.
var live_info: Dictionary = {}:
	set(value):
		live_info = value
		if is_node_ready():
			_refresh()
## The cost shown instead of the card's own (the live cost in combat), -1 for none. A dynamic cost card without an
## override shows "X+1".
var cost_override: int = -1:
	set(value):
		cost_override = value
		if is_node_ready():
			_refresh_cost()
## Visual selection state (for pickers).
@export var selected: bool = false:
	set(value):
		selected = value
		if is_node_ready():
			_refresh_style()
## Dimmed look for unplayable / disabled cards.
@export var dimmed: bool = false:
	set(value):
		dimmed = value
		modulate = Color(1, 1, 1, 0.45) if dimmed else Color.WHITE
## Show the moon badge of a spender (the Moonlight its spend gate asks) on the art's top right corner.
@export var show_spend_badge: bool = true:
	set(value):
		show_spend_badge = value
		if is_node_ready():
			_refresh_spend_badge()
## While the card is held over the sequence column (the play preview): -1 nothing, 1 its gate would light (pay),
## 0 it would stay unlit (the same numbers as [code]SequenceEntry.GATE_*[/code]). The badge and the "Spend N:" clause
## light or grey by it, so the card never says two different things.
var spend_preview: int = -1:
	set(value):
		spend_preview = value
		if is_node_ready():
			_refresh_spend_badge()
			if card != null:
				_rules_label.text = _rules_bbcode()
## Show the keyword tooltip beside the card while it is hovered.
@export var show_keyword_tooltip: bool = true:
	set(value):
		show_keyword_tooltip = value
		if not value:
			_hide_tooltip()

@export_group("Spend clause")
## Colour of a "Spend N:" clause the Moonlight pool can pay now (and of every clause where there is no pool to read).
@export var spend_lit_color: Color = Color(0.55, 0.78, 1.0)
## Colour of a "Spend N:" clause the pool cannot pay now.
@export var spend_grey_color: Color = Color(0.62, 0.62, 0.68)
## Colour of the moon badge's number: as written, when the held card would light, when it would stay unlit.
@export var spend_badge_color: Color = Color(1.0, 0.92, 0.65)
@export var spend_badge_lit_color: Color = Color(1.0, 0.98, 0.85)
@export var spend_badge_unlit_color: Color = Color(0.62, 0.62, 0.7)
## The badge's background and border: as written, would light, would stay unlit.
@export var spend_badge_bg: Color = Color(0.07, 0.05, 0.12, 0.92)
@export var spend_badge_border: Color = Color(1.0, 0.86, 0.4, 0.9)
@export var spend_badge_lit_bg: Color = Color(0.5, 0.36, 0.04, 0.95)
@export var spend_badge_lit_border: Color = Color(1.0, 0.95, 0.6)
@export var spend_badge_unlit_bg: Color = Color(0.12, 0.12, 0.15, 0.95)
@export var spend_badge_unlit_border: Color = Color(0.45, 0.45, 0.5)
@export_group("Spore overlay")
## Sickly tint laid over a spored card.
@export var spore_tint: Color = Color(0.62, 0.78, 0.12, 0.3)
## Colour of the spore blobs.
@export var spore_blob_color: Color = Color(0.78, 0.86, 0.25, 0.9)
## Colour of the blobs' dark cores and the overlay rim.
@export var spore_core_color: Color = Color(0.28, 0.36, 0.05, 0.95)
## How many spore blobs are drawn over the card.
@export_range(0, 60) var spore_blob_count: int = 22
@export_group("")

@onready var _name_label: Label = %NameLabel
@onready var _cost_label: Label = %CostLabel
@onready var _art: ArtView = %Art
@onready var _rules_label: RichTextLabel = %RulesLabel
@onready var _rarity_label: Label = %RarityLabel
@onready var _spore_overlay: Control = %SporeOverlay
@onready var _hex_border: ColorRect = %HexBorder
@onready var _spend_badge: PanelContainer = %SpendBadge
@onready var _spend_icon: MoonIcon = %SpendIcon
@onready var _spend_label: Label = %SpendLabel

## The card's border, corners and margins (its centre is not drawn: [method _draw] fills the body first).
var _style: StyleBoxFlat
## The panel's own style box: only the content margins of [member _style].
var _frame: StyleBoxEmpty
## The body colours from [method CardKindPalette.body_colors_of], left to right.
var _body_colors: Array[Color] = [Color(0.16, 0.13, 0.18)]
var _tooltip: KeywordTooltip
## The moon badge's own style box (its colours follow [member spend_preview]).
var _badge_style: StyleBoxFlat
## Hovered now (pointer, or a touch selection through [method simulate_hover]).
var _hovered: bool = false
## Touch mode: the gesture of the finger on the card.
var _gesture: TouchGesture


func _ready() -> void:
	custom_minimum_size = SIZE
	_style = (get_theme_stylebox(&"panel") as StyleBoxFlat).duplicate() if get_theme_stylebox(&"panel") is StyleBoxFlat else StyleBoxFlat.new()
	# The panel only keeps the margins: the body (one or two colours) and the border are drawn in _draw.
	_style.draw_center = false
	_frame = StyleBoxEmpty.new()
	add_theme_stylebox_override(&"panel", _frame)
	mouse_entered.connect(_on_pointer_over.bind(true))
	mouse_exited.connect(_on_pointer_over.bind(false))
	if not Engine.is_editor_hint():
		_gesture = TouchGesture.from_settings(InputMode.settings)
		InputMode.mode_changed.connect(func(_touch: bool) -> void: _apply_input_mode())
		_apply_input_mode()
	_spore_overlay.draw.connect(_draw_spores)
	_setup_hex_border()
	_badge_style = (_spend_badge.get_theme_stylebox(&"panel") as StyleBoxFlat).duplicate()
	_spend_badge.add_theme_stylebox_override(&"panel", _badge_style)
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree():
			_hide_tooltip())
	_refresh()


## Test hook: acts as if the pointer entered ([param over] true) or left the card (same path as real hover).
func simulate_hover(over: bool) -> void:
	_set_hovered(over)


## The pointer entered or left the card: a hover on mouse and keyboard; touch has no hover.
func _on_pointer_over(over: bool) -> void:
	if not _is_touch():
		_set_hovered(over)


func _is_touch() -> bool:
	return not Engine.is_editor_hint() and InputMode.is_touch()


## Touch mode passes the finger on to the parents (a ScrollContainer scrolls a list of cards by dragging); the
## mouse keeps the card's own filter. Callers that change mouse_filter themselves win.
func _apply_input_mode() -> void:
	if _is_touch() and mouse_filter == Control.MOUSE_FILTER_STOP:
		mouse_filter = Control.MOUSE_FILTER_PASS
	elif not _is_touch() and mouse_filter == Control.MOUSE_FILTER_PASS:
		mouse_filter = Control.MOUSE_FILTER_STOP
	if _is_touch():
		_hide_tooltip()


## Touch mode's hover: a long press opens the card inspector (InputMode calls this).
func touch_long_pressed(_at: Vector2) -> bool:
	if card == null:
		return false
	_gesture.cancel()
	InputMode.inspect_card(card, live_info)
	return true


func _set_hovered(over: bool) -> void:
	_hovered = over
	hovered_changed.emit(self, over)
	if over:
		_show_tooltip()
	else:
		_hide_tooltip()


func _show_tooltip() -> void:
	if Engine.is_editor_hint() or not show_keyword_tooltip or card == null or not is_inside_tree():
		return
	var entries: Array[KeywordEntry] = KeywordGlossary.get_default().entries_for(card, live_info)
	if entries.is_empty():
		_hide_tooltip()
		return
	if _tooltip == null:
		_tooltip = TOOLTIP_SCENE.instantiate() as KeywordTooltip
		add_child(_tooltip)
	_tooltip.show_entries(entries, self)


func _hide_tooltip() -> void:
	if _tooltip != null:
		_tooltip.hide_tooltip()


func _gui_input(event: InputEvent) -> void:
	if _is_touch():
		_touch_gui_input(event)
		return
	var mb := event as InputEventMouseButton
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT or not mb.pressed:
		return
	_hide_tooltip()
	if mb.double_click:
		double_clicked.emit(self)
	else:
		clicked.emit(self)


## Touch mode: clicks on release (a tap), double clicks on a quick second tap, reports a drag once the finger slides.
func _touch_gui_input(event: InputEvent) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	var motion := event as InputEventMouseMotion
	if motion != null:
		if _gesture.is_down() and _gesture.move(motion.position, now) == TouchGesture.Kind.DRAG:
			touch_drag_started.emit(self)
		return
	var mb := event as InputEventMouseButton
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if mb.pressed:
		_gesture.press(mb.position, now)
		return
	if not _gesture.is_down():
		return
	var kind: TouchGesture.Kind = _gesture.release(mb.position, now)
	if InputMode.gesture_consumed():
		return
	if kind == TouchGesture.Kind.TAP:
		clicked.emit(self)
	elif kind == TouchGesture.Kind.DOUBLE_TAP:
		double_clicked.emit(self)


func _refresh() -> void:
	_hide_tooltip()
	_spore_overlay.visible = card != null and card.is_spored()
	_spore_overlay.queue_redraw()
	_hex_border.visible = card != null and card.hexed
	_refresh_spend_badge()
	if card == null:
		_name_label.text = "-"
		_cost_label.text = ""
		_rules_label.text = ""
		_rarity_label.text = ""
		_art.texture = null
		_art.label_text = ""
		_refresh_style()
		return
	_name_label.text = card.display_name
	_fit_name()
	_refresh_cost()
	_rules_label.text = _rules_bbcode()
	var kind_name: String = CardKindPalette.get_default().name_of(card.kind)
	_rarity_label.text = kind_name if card.rarity == CardData.Rarity.COMMON else "%s · %s" % [kind_name, ["", "Uncommon", "Rare", "Legendary"][card.rarity]]
	_art.texture = card.art
	_art.color = card.placeholder_color
	_art.label_text = "" if card.art else "art"
	_refresh_style()
	# Touch: a selected card keeps its keyword box while its live numbers change.
	if _hovered and _is_touch():
		_show_tooltip.call_deferred()


## The rules text as BBCode, centred. A "Spend N:" clause is moon blue; with a fight's live numbers it is lit when the
## Moonlight pool can pay it now and grey when it cannot (PRD moonlight-currency FR-16); while the card is held over the
## column ([member spend_preview]) it follows the play preview instead. A card with its own rules text
## is drawn as written.
func _rules_bbcode() -> String:
	var live: bool = not live_info.is_empty()
	var pieces: PackedStringArray = []
	if not card.rules_text.is_empty():
		pieces.append(_bb_escape(card.get_live_rules_text(live_info) if live else card.get_rules_text()))
	else:
		for part: Dictionary in card.rules_parts(live_info, live):
			var text: String = _bb_escape(part["text"])
			if part["clause"]:
				# "Spend 2:" never breaks between the word and its number.
				text = text.replace("Spend ", "Spend\u00a0")
				# Held over the column, the play preview decides (it sees the replay fill the meter first); otherwise
				# the meter as it is now.
				var lit: bool = spend_preview == 1 if spend_preview >= 0 else (part["lit"] or not live)
				var tint: Color = spend_lit_color if lit else spend_grey_color
				text = "[color=#%s]%s[/color]" % [tint.to_html(false), text]
			pieces.append(text)
	return "[center]%s[/center]" % ". ".join(pieces)


## The moon badge (PRD new-moonlight-meter FR-22): a spender shows the Moonlight it asks, also in the peeking hand;
## while held over the column it lights or greys by [member spend_preview].
func _refresh_spend_badge() -> void:
	var cost: int = card.spend_cost() if card != null else -1
	_spend_badge.visible = show_spend_badge and cost >= 0
	if not _spend_badge.visible:
		return
	_spend_label.text = str(cost)
	var tint: Color = spend_badge_color
	var bg: Color = spend_badge_bg
	var border: Color = spend_badge_border
	match spend_preview:
		1:
			_spend_icon.state = MoonIcon.State.LIT
			tint = spend_badge_lit_color
			bg = spend_badge_lit_bg
			border = spend_badge_lit_border
		0:
			_spend_icon.state = MoonIcon.State.UNLIT
			tint = spend_badge_unlit_color
			bg = spend_badge_unlit_bg
			border = spend_badge_unlit_border
		_:
			_spend_icon.state = MoonIcon.State.PLAIN
	_spend_label.add_theme_color_override(&"font_color", tint)
	if _badge_style != null:
		_badge_style.bg_color = bg
		_badge_style.border_color = border


static func _bb_escape(text: String) -> String:
	return text.replace("[", "[lb]")


## Long names (merged cards) drop to the readable minimum, then wrap onto more lines (the label autowraps).
func _fit_name() -> void:
	var font: Font = _name_label.get_theme_font(&"font")
	var width: float = SIZE.x - 80.0  # the name shares its row with the cost corner
	var size: int = NAME_FONT_SIZE
	if font != null and font.get_string_size(_name_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
		size = NAME_FONT_MIN
	_name_label.add_theme_font_size_override(&"font_size", size)


func _refresh_cost() -> void:
	if card == null:
		return
	if card.wildcard:
		_cost_label.text = ""  # A Wildcard links to anything: no cost corner, wherever the card is drawn.
	elif cost_override >= 0:
		_cost_label.text = str(cost_override)
	else:
		_cost_label.text = "X+1" if card.dynamic_cost else str(card.cost)


func _refresh_style() -> void:
	if _style == null:
		return
	# The body takes the card's colours from what it does (PRD new-moonlight-meter FR-18, FR-19), darkened for the
	# text; the kind label keeps its kind's tint.
	var palette: CardKindPalette = CardKindPalette.get_default()
	_body_colors = [Color(0.16, 0.13, 0.18)]
	_rarity_label.remove_theme_color_override(&"font_color")
	if card != null:
		_body_colors = palette.body_colors_of(card)
		_rarity_label.add_theme_color_override(&"font_color", palette.color_of(card.kind).lightened(0.3))
	_style.set_border_width_all(6 if selected else 3)
	var rarity_border: Color = Color(0.7, 0.65, 0.55)
	if card != null:
		rarity_border = [Color(0.7, 0.65, 0.55), Color(0.4, 0.7, 1.0), Color(1.0, 0.75, 0.2), CardKindPalette.get_default().legendary_border_color][card.rarity]
	_style.border_color = Color(0.3, 1.0, 0.5) if selected else rarity_border
	_style.set_corner_radius_all(10)
	_style.set_content_margin_all(8)
	for side: int in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		_frame.set_content_margin(side, _style.get_margin(side))
	queue_redraw()


func _draw() -> void:
	if _style == null:
		return
	var rect := Rect2(Vector2.ZERO, size)
	CardFill.draw(self, rect, _body_colors, _style.corner_radius_top_left)
	draw_style_box(_style, rect)


## The parasite overlay of a spored card: a sickly tint and rim over the whole card, and spore blobs clustered on
## the art and along the edges (a fixed pattern, so it does not flicker between redraws).
func _draw_spores() -> void:
	var margin: float = _style.get_margin(SIDE_LEFT) if _style != null else 0.0
	var area := Rect2(-Vector2(margin, margin), _spore_overlay.size + Vector2(margin, margin) * 2.0)
	var tint := StyleBoxFlat.new()
	tint.bg_color = spore_tint
	tint.border_color = spore_core_color
	tint.set_border_width_all(2)
	tint.set_corner_radius_all(10)
	_spore_overlay.draw_style_box(tint, area)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7331
	for i: int in spore_blob_count:
		var point: Vector2
		if i % 2 == 0:
			# Along an edge.
			var t: float = rng.randf()
			match i % 4:
				0:
					point = Vector2(area.position.x + rng.randf_range(2, 14), area.position.y + t * area.size.y)
				_:
					point = Vector2(area.end.x - rng.randf_range(2, 14), area.position.y + t * area.size.y)
		else:
			# On the art (upper part), leaving the rules text readable.
			point = area.position + Vector2(rng.randf() * area.size.x, rng.randf_range(0.15, 0.45) * area.size.y)
		var radius: float = rng.randf_range(4.5, 10.0)
		_spore_overlay.draw_circle(point, radius, spore_blob_color)
		_spore_overlay.draw_circle(point + Vector2(radius * 0.2, -radius * 0.2), radius * 0.45, spore_core_color)
		for j: int in 2:
			var offset := Vector2.from_angle(rng.randf() * TAU) * radius * rng.randf_range(1.3, 2.0)
			_spore_overlay.draw_circle(point + offset, radius * 0.3, spore_blob_color)


## The animated iridescent border of a hexed card: its own shader material (the look's colours and speeds), drawn over
## the card's edge only.
func _setup_hex_border() -> void:
	var look: HexedLook = HexedLook.get_default()
	var mat := _hex_border.material as ShaderMaterial
	if mat == null:
		return
	mat = mat.duplicate() as ShaderMaterial
	_hex_border.material = mat
	mat.set_shader_parameter(&"rect_size", size)
	mat.set_shader_parameter(&"border_px", look.border_width)
	mat.set_shader_parameter(&"purple", look.purple)
	mat.set_shader_parameter(&"gold", look.gold)
	mat.set_shader_parameter(&"highlight", look.highlight)
	mat.set_shader_parameter(&"flow_speed", look.flow_speed)
	mat.set_shader_parameter(&"flow_cycles", float(look.flow_cycles))
	mat.set_shader_parameter(&"sweep_period", look.sweep_period)
	mat.set_shader_parameter(&"sweep_width", look.sweep_width)
	mat.set_shader_parameter(&"sweep_strength", look.sweep_strength)
	resized.connect(func() -> void: mat.set_shader_parameter(&"rect_size", size))
