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
const ART_HEIGHT := 86.0
const MIN_ART_HEIGHT := 24.0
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
## While the card is held over the sequence column (the play preview): -1 nothing, 1 its gate would light (pay),
## 0 it would stay unlit (the same numbers as [code]SequenceEntry.GATE_*[/code]). The moon cost clause lights or greys
## by it.
var spend_preview: int = -1:
	set(value):
		spend_preview = value
		if is_node_ready():
			if card != null:
				_rules_label.text = _rules_bbcode()
## Show the keyword tooltip beside the card while it is hovered.
@export var show_keyword_tooltip: bool = true:
	set(value):
		show_keyword_tooltip = value
		if not value:
			_hide_tooltip()

@export_group("Moon cost clause")
## The moon glyph that opens a spender's clause, before its Moonlight cost ("(moon)2: Draw 2 cards", like a mana symbol;
## PRD new-moonlight-meter FR-22). White art, tinted by the colours below.
@export var moon_glyph: Texture2D = preload("res://assets/art/ui/moon_glyph.png")
## Height of the moon glyph in the rules text, in pixels.
@export_range(12, 64) var moon_glyph_size: int = 26
## Colour of the moon glyph when the clause is lit (or there is no meter to read), and when it is not.
@export var moon_glyph_color: Color = Color(1.0, 0.86, 0.3)
@export var moon_glyph_grey_color: Color = Color(0.6, 0.6, 0.68)
## Colour of a moon cost clause the Moonlight meter can pay now (and of every clause where there is no meter to read).
@export var spend_lit_color: Color = Color(0.55, 0.78, 1.0)
## Colour of a moon cost clause the meter cannot pay now.
@export var spend_grey_color: Color = Color(0.72, 0.72, 0.77)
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

@onready var _inset: MarginContainer = %Inset
@onready var _name_label: Label = %NameLabel
@onready var _cost_label: Label = %CostLabel
@onready var _art: ArtView = %Art
@onready var _rules_label: RichTextLabel = %RulesLabel
@onready var _rarity_label: Label = %RarityLabel
@onready var _spore_overlay: Control = %SporeOverlay
@onready var _hex_border: ColorRect = %HexBorder

## The card's border, corners and margins (its centre is not drawn: [method _draw] fills the body first).
var _style: StyleBoxFlat
## The panel's own style box: only the content margins of [member _style].
var _frame: StyleBoxEmpty
## The body colours from [method CardKindPalette.body_colors_of], left to right.
var _body_colors: Array[Color] = [Color(0.16, 0.13, 0.18)]
var _tooltip: KeywordTooltip
## The rules text width [method _fit_art] last measured with.
var _fitted_width: float = -1.0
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
	_rules_label.resized.connect(_on_rules_resized)
	_setup_hex_border()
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


## In the editor a card is only its exported values: the scripts that write its rules text and pick its colours do not
## run there.
func _is_editor_stand_in() -> bool:
	return Engine.is_editor_hint() and card != null and not (card.get_script() as Script).is_tool()


## The card as far as the editor can show it (previews such as tools/text_style): its name, cost and a sample text.
func _refresh_editor() -> void:
	_name_label.text = card.display_name
	_fit_name()
	_cost_label.text = str(card.cost)
	_rules_label.text = "[center]Deal 3 damage to every enemy\nGain 2 block[/center]"
	_rarity_label.text = "Attack"
	_art.texture = card.art
	_art.label_text = "" if card.art else "art"
	_body_colors = [Color(0.36, 0.1, 0.1)]
	queue_redraw()


func _refresh() -> void:
	_hide_tooltip()
	if _is_editor_stand_in():
		_refresh_editor()
		return
	_spore_overlay.visible = card != null and card.is_spored()
	_spore_overlay.queue_redraw()
	_hex_border.visible = card != null and card.hexed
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
	_fit_art.call_deferred()
	var kind_name: String = CardKindPalette.get_default().name_of(card.kind)
	_rarity_label.text = kind_name if card.rarity == CardData.Rarity.COMMON else "%s · %s" % [kind_name, ["", "Uncommon", "Rare", "Legendary"][card.rarity]]
	_art.texture = card.art
	_art.color = card.placeholder_color
	_art.label_text = "" if card.art else "art"
	_refresh_style()
	# Touch: a selected card keeps its keyword box while its live numbers change.
	if _hovered and _is_touch():
		_show_tooltip.call_deferred()


## The rules text as BBCode, centred. A spender's clause opens with the moon glyph and its cost, like a mana symbol
## ("(moon)2: Draw 2 cards"), and is moon blue; with a fight's live numbers it is lit when the Moonlight meter can pay
## it now and grey when it cannot (PRD moonlight-currency FR-16); while the card is held over the column
## ([member spend_preview]) it follows the play preview instead. A card with its own rules text
## is drawn as written.
func _rules_bbcode() -> String:
	var live: bool = not live_info.is_empty()
	var pieces: PackedStringArray = []
	if not card.rules_text.is_empty():
		pieces.append(_bb_escape(card.get_live_rules_text(live_info) if live else card.get_rules_text()))
	else:
		# Like a Magic card: keywords share the first line, then every effect gets a line of its own, and every effect of
		# a spend clause too (the glyph opens the first, the rest keep the clause's colour).
		var keyword_count: int = card.keywords().size()
		var keywords: PackedStringArray = []
		for part: Dictionary in card.rules_parts(live_info, live):
			if keywords.size() < keyword_count and not part["clause"]:
				keywords.append(_bb_escape(part["text"]))
				if keywords.size() == keyword_count:
					pieces.append(", ".join(keywords))
				continue
			if not part["clause"]:
				pieces.append(_bb_escape(_capitalized(part["text"])))
				continue
			# Held over the column, the play preview decides; otherwise the meter as it is now.
			var lit: bool = spend_preview == 1 if spend_preview >= 0 else (part["lit"] or not live)
			var tint: Color = spend_lit_color if lit else spend_grey_color
			var items: PackedStringArray = part.get("items", PackedStringArray())
			var first: String = _bb_escape(_capitalized(items[0])) if not items.is_empty() else ""
			pieces.append("%s[color=#%s]%d:%s[/color]" % [_moon_glyph_bbcode(lit), tint.to_html(false), part["cost"],
					" " + first if first != "" else ""])
			for i: int in range(1, items.size()):
				pieces.append("[color=#%s]%s[/color]" % [tint.to_html(false), _bb_escape(_capitalized(items[i]))])
	return "[center]%s[/center]" % "\n".join(pieces)


static func _capitalized(text: String) -> String:
	return text if text.is_empty() else text.left(1).to_upper() + text.substr(1)


## The moon glyph as an inline image, gold when [param lit], grey otherwise; empty without a glyph texture.
func _moon_glyph_bbcode(lit: bool) -> String:
	if moon_glyph == null or moon_glyph.resource_path.is_empty():
		return "Spend\u00a0"
	var tint: Color = moon_glyph_color if lit else moon_glyph_grey_color
	return "[img=%dx%d color=#%s]%s[/img]" % [moon_glyph_size, moon_glyph_size, tint.to_html(false), moon_glyph.resource_path]


static func _bb_escape(text: String) -> String:
	return text.replace("[", "[lb]")


## A card with a lot of rules text gives its art strip the height it needs: the card stays [constant SIZE] tall instead
## of growing (the art keeps at least [constant MIN_ART_HEIGHT]).
func _fit_art() -> void:
	if not is_inside_tree() or card == null:
		return
	_art.custom_minimum_size.y = ART_HEIGHT
	_art.visible = true
	_rules_label.add_theme_constant_override(&"line_separation", -5)
	# Before its first layout the label has no width and its text measures as a tall column: wait for the real one
	# (_on_rules_resized).
	_fitted_width = _rules_label.size.x
	if _fitted_width < SIZE.x * 0.5:
		return
	var vbox: Control = _art.get_parent() as Control
	var excess: float = vbox.get_combined_minimum_size().y + 16.0 - SIZE.y
	if excess > 0.0:
		_art.custom_minimum_size.y = maxf(MIN_ART_HEIGHT, ART_HEIGHT - excess)
		excess -= ART_HEIGHT - _art.custom_minimum_size.y
	if excess > 0.0:
		# Still too tall (a merged card): tighter lines, then no art strip at all.
		_rules_label.add_theme_constant_override(&"line_separation", -9)
		excess = vbox.get_combined_minimum_size().y + 16.0 - SIZE.y
		if excess > 0.0:
			_art.visible = false
	# Outside a container nothing shrinks the card back from the tall column measured before the first layout.
	if not get_parent() is Container and size.y > SIZE.y:
		size.y = SIZE.y


## The rules text got another width (the first layout, the inset of a hexed card): its height changed too.
func _on_rules_resized() -> void:
	if not is_equal_approx(_rules_label.size.x, _fitted_width):
		_fit_art.call_deferred()


## Long names (merged cards) drop to the readable minimum, then wrap onto more lines (the label autowraps).
func _fit_name() -> void:
	var font: Font = _name_label.get_theme_font(&"font")
	# The name shares its row with the cost corner, between the card's margins.
	var width: float = SIZE.x - 16.0 - 2.0 * _side_inset() - _cost_label.custom_minimum_size.x
	var role := TextStyle.Role.BODY
	if font != null and font.get_string_size(_name_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, TextStyle.px(role)).x > width:
		role = TextStyle.Role.SMALL
	_name_label.theme_type_variation = TextStyle.label_type(role)


## Room left free inside the card's margin: none, or the width of a hexed card's ring.
func _side_inset() -> int:
	return ceili(HexedLook.get_default().border_width) + 1 if card != null and card.hexed else 0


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
	if _style == null or _is_editor_stand_in():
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
	# A hexed card's ring runs along the inside of the margin: the text and the art keep clear of it.
	var inset: int = _side_inset()
	_inset.add_theme_constant_override(&"margin_left", inset)
	_inset.add_theme_constant_override(&"margin_right", inset)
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
