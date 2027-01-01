@tool
class_name CardView
extends PanelContainer
## Displays a [CardData] as a card: name, cost, art and rules text (SDD 11.3), no kind name (ADR card-colours-show-utility-halves-and-linkers-are-their-own-pink-kind); the body
## takes the card's colours from what it does ([method CardKindPalette.colors_of]). Shared by combat, dungeon perks and
## rewards. The face behind the labels (frame by rarity, cost gem, panels, procedural art when the card has none, the foil
## of its rarity and the glare under the pointer) is one shader, [code]card_face.gdshader[/code], tuned by
## [CardFaceLook]; a hexed card's frame flows purple and gold ([HexedLook]).
## A card of a school with a [CardPageLook] (Dreams) is a white spell page instead, [code]card_page.gdshader[/code], with
## its own labels (Page in the scene): the symbol under the mana gem names the kind, the metal and studs the rarity, and
## the art window never changes size: a long text gets smaller.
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
const FACE_SHADER: Shader = preload("res://core/ui/card_face.gdshader")
const PAGE_SHADER: Shader = preload("res://core/ui/card_page.gdshader")
## Content margin (name, art, text) from the card's edge, in pixels; the panels are drawn just inside the frame.
const CONTENT_MARGIN := 8
## Line height of a spell page's rules text and of its name, as a share of the letter size.
const PAGE_LINE := 1.08
const PAGE_NAME_LINE := 0.9
## The ribbon of a spell page, in pixels: spores never cover it.
const PAGE_RIBBON := Rect2(4, 0, 58, 122)
## The mana gem of a spell page (GEM in the shader), and how much of its width the cost may fill.
const PAGE_GEM := Rect2(4, 4, 58, 58)
const PAGE_COST_WIDTH := 40.0
## Where the pointer is taken to be on a card hovered without one (a touch selection): near the top left.
const TOUCH_POINTER := Vector2(0.3, 0.22)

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
## Why the card cannot be picked here ("Needs a different kind"), or "": the mouse shows it as the hover tooltip, a
## touch long press as a bubble instead of the card inspector.
var blocked_reason: String = "":
	set(value):
		blocked_reason = value
		tooltip_text = value
## While the card is held over the sequence column (the play preview): -1 nothing, 1 its gate would light (pay),
## 0 it would stay unlit (the same numbers as [code]SequenceEntry.GATE_*[/code]). The moon cost clause lights or greys
## by it.
var spend_preview: int = -1:
	set(value):
		spend_preview = value
		if is_node_ready():
			if card != null:
				_rules_label.text = _rules_bbcode()
				if _page != null:
					_fit_page_rules()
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
## The ghost glyph that opens a Fear spender's clause, and its colour while lit.
@export var fear_glyph: Texture2D = preload("res://assets/art/ui/fear_glyph.png")
@export var fear_glyph_color: Color = Color8(195, 155, 240)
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
## Sickly tint laid over a spored card (Parasite red shadow).
@export var spore_tint: Color = Color(0.639, 0.122, 0.2, 0.3)
## Colour of the spore blobs (Parasite red light).
@export var spore_blob_color: Color = Color(1.0, 0.541, 0.4, 0.95)
## Colour of the blobs' dark cores and the overlay rim (Parasite red dark).
@export var spore_core_color: Color = Color(0.361, 0.071, 0.157, 0.95)
## How many spore blobs are drawn over the card.
@export_range(0, 60) var spore_blob_count: int = 22
@export_group("")

## The labels in use: those of the older face or those of the spell page ([method _pick_face]).
@onready var _name_label: Label = %NameLabel
@onready var _cost_label: Label = %CostLabel
@onready var _header: Control = %Header
@onready var _art: Control = %Art
@onready var _rules_label: RichTextLabel = %RulesLabel
@onready var _spore_overlay: Control = %SporeOverlay

## The face shader's material, this card's own.
var _face: ShaderMaterial
## The spell page look of the card's school, null for the older face.
var _page: CardPageLook
## The page shows the short wording of the rules text.
var _shortened: bool = false
## The panel's own style box: only the content margins.
var _frame: StyleBoxEmpty
## How hovered the face looks (0..1), easing toward [member _hovered]; the pointer in UV over the card.
var _hover_amount: float = 0.0
var _pointer: Vector2 = Vector2(0.5, 0.5)
## Set by [method simulate_pointer]: the pointer stays there instead of following the mouse.
var _pointer_pinned: bool = false
var _tooltip: KeywordTooltip
## The rules text width [method _fit_art] last measured with.
var _fitted_width: float = -1.0
## Hovered now (pointer, or a touch selection through [method simulate_hover]).
var _hovered: bool = false
## Touch mode: the gesture of the finger on the card.
var _gesture: TouchGesture


func _ready() -> void:
	custom_minimum_size = SIZE
	# The panel only keeps the margins: the whole face is drawn in _draw through the face shader.
	_frame = StyleBoxEmpty.new()
	_frame.set_content_margin_all(CONTENT_MARGIN)
	add_theme_stylebox_override(&"panel", _frame)
	resized.connect(_update_layout)
	for part: Control in [_header, _cost_label, _art, _rules_label]:
		part.item_rect_changed.connect(_update_layout)
	_art.visibility_changed.connect(_update_layout)
	_pick_face()
	mouse_entered.connect(_on_pointer_over.bind(true))
	mouse_exited.connect(_on_pointer_over.bind(false))
	if not Engine.is_editor_hint():
		_gesture = TouchGesture.from_settings(InputMode.settings)
		InputMode.mode_changed.connect(func(_touch: bool) -> void: _apply_input_mode())
		_apply_input_mode()
	_spore_overlay.draw.connect(_draw_spores)
	(%RulesLabel as Control).resized.connect(_on_rules_resized)
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree():
			_hide_tooltip())
	_refresh()


## Test hook: acts as if the pointer entered ([param over] true) or left the card (same path as real hover).
func simulate_hover(over: bool) -> void:
	_set_hovered(over)


## Screenshot hook: holds the face's pointer at [param uv] (0..1 over the card) instead of following the mouse.
func simulate_pointer(uv: Vector2) -> void:
	_pointer_pinned = true
	_pointer = uv
	_hover_amount = 1.0 if _hovered else _hover_amount
	_push_pointer()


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
func touch_long_pressed(at: Vector2) -> bool:
	if card == null:
		return false
	_gesture.cancel()
	if not blocked_reason.is_empty():
		InputMode.show_tooltip(blocked_reason, at, self)
		return true
	InputMode.inspect_card(card, live_info)
	return true


func _set_hovered(over: bool) -> void:
	_hovered = over
	if over and not _pointer_pinned and (_is_touch() or Engine.is_editor_hint()):
		_pointer = TOUCH_POINTER
	set_process(true)
	hovered_changed.emit(self, over)
	if over:
		_show_tooltip()
	else:
		_hide_tooltip()


func _show_tooltip() -> void:
	if Engine.is_editor_hint() or not show_keyword_tooltip or card == null or not is_inside_tree():
		return
	# A blocked card's hover tells why (its native tooltip), not its keywords.
	if not blocked_reason.is_empty():
		_hide_tooltip()
		return
	var entries: Array[KeywordEntry] = KeywordGlossary.get_default().entries_for(card, live_info)
	if entries.is_empty() and _page == null:
		_hide_tooltip()
		return
	if _tooltip == null:
		_tooltip = TOOLTIP_SCENE.instantiate() as KeywordTooltip
		add_child(_tooltip)
	var full_text: KeywordEntry = full_text_entry()
	if full_text != null:
		entries.push_front(full_text)
	_tooltip.show_entries(entries, self, card if _page != null else null)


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
	if _page != null:
		_fit_page_cost()
	_rules_label.text = "[center]Deal 3 damage to every enemy\nGain 2 block[/center]"
	_refresh_style()


func _refresh() -> void:
	_hide_tooltip()
	_pick_face()
	if _is_editor_stand_in():
		_refresh_editor()
		return
	_spore_overlay.visible = card != null and card.is_spored()
	_spore_overlay.queue_redraw()
	if card == null:
		_name_label.text = "-"
		_cost_label.text = ""
		_rules_label.text = ""
		_refresh_style()
		return
	_name_label.text = card.display_name
	_fit_name()
	_refresh_cost()
	_shortened = false
	_rules_label.text = _rules_bbcode()
	if _page != null:
		_fit_page_rules()
	else:
		_fit_art.call_deferred()
	_refresh_style()
	# Touch: a selected card keeps its keyword box while its live numbers change.
	if _hovered and _is_touch():
		_show_tooltip.call_deferred()


## The rules text as BBCode, centred. A spender's clause opens with the moon glyph and its cost, like a mana symbol
## ("(moon)2: Draw 2 cards"), and is moon blue; with a fight's live numbers it is lit when the Moonlight meter can pay
## it now and grey when it cannot (PRD moonlight-currency FR-16); while the card is held over the column
## ([member spend_preview]) it follows the play preview instead. A card with its own rules text
## is drawn as written. [param short]: in the shorter wording of the page ([CardShortWording]).
func _rules_bbcode(short: bool = false) -> String:
	var live: bool = not live_info.is_empty()
	var pieces: PackedStringArray = []
	var keyword_line: bool = false
	var first_is_clause: bool = false
	if not card.rules_text.is_empty():
		pieces.append(_bb_escape(card.get_live_rules_text(live_info) if live else card.get_rules_text()))
	else:
		# Like a Magic card: keywords share the first line, then every effect gets a line of its own, and every effect of
		# a spend clause too (the glyph opens the first, the rest keep the clause's colour).
		var keyword_count: int = card.keywords().size()
		var keywords: PackedStringArray = []
		for part: Dictionary in card.rules_parts(live_info, live):
			if keywords.size() < keyword_count and not part["clause"]:
				keywords.append(_bb_escape(_worded(part["text"], short)))
				if keywords.size() == keyword_count:
					# The short wording may drop a keyword the card shows elsewhere (the cost in the gem).
					var shown: PackedStringArray = Array(keywords).filter(func(word: String) -> bool: return word != "")
					if not shown.is_empty():
						pieces.append(", ".join(shown))
						keyword_line = true
				continue
			if not part["clause"]:
				pieces.append(_bb_escape(_worded(part["text"], short)))
				continue
			if pieces.size() == 1:
				first_is_clause = true
			# Held over the column, the play preview decides; otherwise the meter as it is now.
			var lit: bool = spend_preview == 1 if spend_preview >= 0 else (part["lit"] or not live)
			var tint: Color = spend_lit_color if lit else spend_grey_color
			if _page != null:
				tint = _page.spend_lit_color if lit else _page.spend_unlit_color
			var items: PackedStringArray = part.get("items", PackedStringArray())
			var first: String = _bb_escape(_worded(items[0], short)) if not items.is_empty() else ""
			var glyph: String = _fear_glyph_bbcode(lit) if part.get("fear", false) else _moon_glyph_bbcode(lit)
			# On a spell page a clause that can be paid is bold too: never told by colour alone.
			var line: String = "[color=#%s]%%s[/color]" % tint.to_html(false)
			if _page != null and lit:
				line = "[b]%s[/b]" % line
			pieces.append(glyph + line % ("%d:%s" % [part["cost"], " " + first if first != "" else ""]))
			for i: int in range(1, items.size()):
				pieces.append(line % _bb_escape(_worded(items[i], short)))
	# The short wording puts the keywords in front of the first sentence instead of on a line of their own.
	var first_line: String = ""
	if short and keyword_line and pieces.size() > 1 and not first_is_clause:
		first_line = pieces[0] + ". "
		pieces.remove_at(0)
	return "[center]%s[/center]" % (first_line + "\n".join(pieces))


## A sentence of the rules text as the card writes it.
func _worded(text: String, short: bool) -> String:
	var line: String = _capitalized(text)
	return _capitalized(_page.short_wording.shorten(line, card.sweep)) if short else line


## The full rules text as a tooltip entry when the card shows a shorter one, else null.
func full_text_entry() -> KeywordEntry:
	if not _shortened:
		return null
	var entry := KeywordEntry.new()
	entry.keyword = "Full text"
	entry.description = (card.get_rules_text() if live_info.is_empty() else card.get_live_rules_text(live_info)) + "."
	return entry


static func _capitalized(text: String) -> String:
	return text if text.is_empty() else text.left(1).to_upper() + text.substr(1)


## The moon glyph as an inline image, gold when [param lit], grey otherwise; empty without a glyph texture.
func _moon_glyph_bbcode(lit: bool) -> String:
	if _page != null:
		var moon: Texture2D = _page.moon_filled if lit else _page.moon_empty
		var color: Color = _page.spend_lit_color if lit else _page.spend_unlit_color
		return "[img=%dx%d color=#%s]%s[/img]" % [_page.moon_size, _page.moon_size, color.to_html(false), moon.resource_path]
	if moon_glyph == null or moon_glyph.resource_path.is_empty():
		return "Spend\u00a0"
	var tint: Color = moon_glyph_color if lit else moon_glyph_grey_color
	return "[img=%dx%d color=#%s]%s[/img]" % [moon_glyph_size, moon_glyph_size, tint.to_html(false), moon_glyph.resource_path]


## The ghost glyph of a Fear cost, like [method _moon_glyph_bbcode].
func _fear_glyph_bbcode(lit: bool) -> String:
	if fear_glyph == null or fear_glyph.resource_path.is_empty():
		return "Spend\u00a0"
	var tint: Color = fear_glyph_color if lit else moon_glyph_grey_color
	return "[img=%dx%d color=#%s]%s[/img]" % [moon_glyph_size, moon_glyph_size, tint.to_html(false), fear_glyph.resource_path]


static func _bb_escape(text: String) -> String:
	return text.replace("[", "[lb]")


## A card with a lot of rules text gives its art strip the height it needs: the card stays [constant SIZE] tall instead
## of growing (the art keeps at least [constant MIN_ART_HEIGHT]).
func _fit_art() -> void:
	if not is_inside_tree() or card == null or _page != null:
		return
	_art.custom_minimum_size.y = ART_HEIGHT
	_art.visible = true
	_rules_label.add_theme_constant_override(&"line_separation", -5)
	# Before its first layout the label has no width and its text measures as a tall column: wait for the real one
	# (_on_rules_resized).
	_fitted_width = _rules_label.size.x
	if _fitted_width < SIZE.x * 0.5:
		return
	var excess: float = _content_height() + 2.0 * CONTENT_MARGIN - SIZE.y
	if excess > 0.0:
		_art.custom_minimum_size.y = maxf(MIN_ART_HEIGHT, ART_HEIGHT - excess)
		excess -= ART_HEIGHT - _art.custom_minimum_size.y
	if excess > 0.0:
		# Still too tall (a merged card): tighter lines, then no art strip at all.
		_rules_label.add_theme_constant_override(&"line_separation", -9)
		excess = _content_height() + 2.0 * CONTENT_MARGIN - SIZE.y
		if excess > 0.0:
			_art.visible = false
	# Outside a container nothing shrinks the card back from the tall column measured before the first layout.
	if not get_parent() is Container and size.y > SIZE.y:
		size.y = SIZE.y


## The height the content needs, from its parts, measured at the widths they will have: the name and the rules text wrap,
## and until the containers sort again (a reward card's face is hidden until it flips) a label can still have a stale
## narrow width, so its cached minimum height is a tall column. That shrank the art of short cards and hid it on others.
func _content_height() -> float:
	var vbox: VBoxContainer = _art.get_parent() as VBoxContainer
	var height: float = 0.0
	var shown: int = 0
	for part: Node in vbox.get_children():
		var control := part as Control
		if control == null or not control.visible:
			continue
		shown += 1
		if control == _rules_label:
			height += _rules_label.get_content_height()
		elif control == _header:
			_name_label.size.x = _name_width()
			height += maxf(_cost_label.get_combined_minimum_size().y, _name_label.get_minimum_size().y)
		else:
			height += control.get_combined_minimum_size().y
	return height + maxf(shown - 1, 0) * vbox.get_theme_constant(&"separation")


## The rules text got another width (the first layout): its height changed too.
func _on_rules_resized() -> void:
	if _page == null and not is_equal_approx(_rules_label.size.x, _fitted_width):
		_fit_art.call_deferred()


## Long names (merged cards) drop to the readable minimum, then wrap onto more lines (the label autowraps).
func _fit_name() -> void:
	if _page != null:
		_fit_page_name()
		return
	var font: Font = _name_label.get_theme_font(&"font")
	var width: float = _name_width()
	var role := TextStyle.Role.BODY
	if font != null and font.get_string_size(_name_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, TextStyle.px(role)).x > width:
		role = TextStyle.Role.SMALL
	_name_label.theme_type_variation = TextStyle.label_type(role)


## The name's width: it shares its row with the cost corner, between the card's margins.
func _name_width() -> float:
	return SIZE.x - 2.0 * CONTENT_MARGIN - _cost_label.custom_minimum_size.x


## The rules text of a spell page: the full text at the normal size when it fits. Else a cauldron card gets smaller
## letters first and the short wording only when that is not enough; any other card the short wording first.
func _fit_page_rules() -> void:
	_shortened = false
	var normal: int = TextStyle.px(TextStyle.Role.SMALL)
	var merged: bool = card != null and card.merged_from.size() == 2
	if _shrink_page_rules(normal, _page.smallest_rules if merged else normal):
		return
	if card != null and _page.short_wording != null and card.rules_text.is_empty():
		var full: String = _rules_label.text
		var short: String = _rules_bbcode(true)
		if short != full:
			_shortened = true
			_rules_label.text = short
	_shrink_page_rules(normal, _page.smallest_rules)


## Sets the largest size from [param px] down to [param smallest] at which the rules fit; false when none does.
func _shrink_page_rules(px: int, smallest: int) -> bool:
	var font: Font = _rules_label.get_theme_font(&"normal_font")
	while true:
		for item: StringName in [&"normal_font_size", &"bold_font_size"]:
			_rules_label.add_theme_font_size_override(item, px)
		_rules_label.add_theme_constant_override(&"line_separation", roundi(px * PAGE_LINE - font.get_height(px)))
		if _rules_label.get_content_height() <= _rules_label.size.y:
			return true
		if px <= smallest:
			return false
		px -= 1
	return false


## The name of a spell page: one line, smaller if needed, then two lines.
func _fit_page_name() -> void:
	var font: Font = _name_label.get_theme_font(&"font")
	var width: float = _name_label.size.x
	# The place set in the scene: a label with two lines grows past it.
	var room: float = _name_label.offset_bottom - _name_label.offset_top
	var px: int = TextStyle.px(TextStyle.Role.SMALL)
	while px > _page.smallest_name and _line_width(font, _name_label.text, px) > width:
		px -= 1
	if _line_width(font, _name_label.text, px) > width:
		while px > _page.smallest_name_two_lines and _name_height(font, px, width) > room:
			px -= 1
	_name_label.add_theme_font_size_override(&"font_size", px)
	_name_label.add_theme_constant_override(&"line_spacing", roundi(px * PAGE_NAME_LINE - font.get_height(px)))


## The height of the wrapped name at [param px], with the page's own line height.
func _name_height(font: Font, px: int, width: float) -> float:
	var natural: float = font.get_multiline_string_size(_name_label.text, HORIZONTAL_ALIGNMENT_CENTER, width, px).y
	return roundf(natural / font.get_height(px)) * px * PAGE_NAME_LINE


static func _line_width(font: Font, text: String, px: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


## The cost of a spell page fits inside the gem ("X+1" is smaller).
func _fit_page_cost() -> void:
	var font: Font = _cost_label.get_theme_font(&"font")
	var px: int = TextStyle.px(_page.cost_role)
	while px > _page.smallest_name_two_lines and _line_width(font, _cost_label.text, px) > PAGE_COST_WIDTH:
		px -= 1
	_cost_label.add_theme_font_size_override(&"font_size", px)
	# A label centres its line, room for accents and tails included; the gem wants the digits themselves in its middle.
	# A big line is taller than the gem, so the label takes its own size round the gem's middle.
	_cost_label.size = _cost_label.get_combined_minimum_size().max(PAGE_GEM.size)
	_cost_label.position = PAGE_GEM.get_center() - _cost_label.size * 0.5 + _ink_offset(font, _cost_label.text, px)


## How far a centred line of [param text] must move for its visible letters to stand in the middle.
func _ink_offset(font: Font, text: String, px: int) -> Vector2:
	var line := TextLine.new()
	line.add_string(text, font, px)
	var server: TextServer = TextServerManager.get_primary_interface()
	var ink := Rect2()
	var x: float = 0.0
	for glyph: Dictionary in server.shaped_text_get_glyphs(line.get_rid()):
		var size_key := Vector2i(px, 0)
		var place: Vector2 = Vector2(x, 0) + glyph.offset + server.font_get_glyph_offset(glyph.font_rid, size_key, glyph.index)
		var letter := Rect2(place, server.font_get_glyph_size(glyph.font_rid, size_key, glyph.index))
		ink = ink.merge(letter) if ink.has_area() else letter
		x += glyph.advance
	if not ink.has_area():
		return Vector2.ZERO
	var middle := Vector2(line.get_line_width() * 0.5, (line.get_line_descent() - line.get_line_ascent()) * 0.5)
	return (middle - ink.get_center()).round()


func _refresh_cost() -> void:
	if card == null:
		return
	if card.wildcard:
		_cost_label.text = ""  # A Wildcard links to anything: no cost corner, wherever the card is drawn.
	elif cost_override >= 0:
		_cost_label.text = str(cost_override)
	else:
		_cost_label.text = "X+1" if card.dynamic_cost else str(card.cost)
	if _page != null:
		_fit_page_cost()
		_face.set_shader_parameter(&"has_gem", not card.wildcard)
	_update_layout.call_deferred()


func _refresh_style() -> void:
	if _face == null:
		return
	if _page != null:
		_refresh_page_style()
		queue_redraw()
		return
	# The body takes the card's colours from what it does (PRD new-moonlight-meter FR-18, FR-19), darkened for the
	# text (there is no kind label on the face: the colours say what the card does); the frame takes the rarity's metal.
	var palette: CardKindPalette = CardKindPalette.get_default()
	var look: CardFaceLook = CardFaceLook.get_default()
	var body: Array[Color] = [Color(0.16, 0.13, 0.18)]
	var rarity: int = CardData.Rarity.COMMON
	var role: int = CardKindPalette.Role.ATTACK if _is_editor_stand_in() else CardKindPalette.role_of(card)
	if _is_editor_stand_in():
		# The editor cannot run the effect scripts that pick a card's colours: a sample attack card.
		body = [Color(0.36, 0.1, 0.1)]
		rarity = card.rarity
	elif card != null:
		body = palette.body_colors_of(card)
		rarity = card.rarity
	_face.set_shader_parameter(&"color_a", body[0])
	_face.set_shader_parameter(&"color_b", body[body.size() - 1])
	_face.set_shader_parameter(&"two_tone", body.size() > 1)
	_face.set_shader_parameter(&"frame_color", look.frame_color_of(rarity))
	_face.set_shader_parameter(&"iridescent_frame", rarity == CardData.Rarity.LEGENDARY)
	_face.set_shader_parameter(&"foil", rarity)
	_face.set_shader_parameter(&"foil_strength", look.foil_of(rarity))
	_face.set_shader_parameter(&"hexed", card != null and card.hexed)
	_face.set_shader_parameter(&"selected", selected)
	_face.set_shader_parameter(&"role", role)
	_face.set_shader_parameter(&"seed", float(absi(hash(card.display_name)) % 1000) / 1000.0 if card != null else 0.0)
	_face.set_shader_parameter(&"has_art", card != null and card.art != null)
	_face.set_shader_parameter(&"art_texture", card.art if card != null else null)
	_update_layout.call_deferred()
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)


## Takes the face of the card's school: a spell page ([CardPageLook]) or the older face, each with its own labels.
func _pick_face() -> void:
	var page: CardPageLook = CardFaceLook.get_default().page_of(card)
	if _face != null and page == _page:
		return
	_page = page
	var on_page: bool = page != null
	(%Inset as Control).visible = not on_page
	(%Page as Control).visible = on_page
	_name_label = %PageName if on_page else %NameLabel
	_cost_label = %PageCost if on_page else %CostLabel
	_rules_label = %PageRules if on_page else %RulesLabel
	# The page's labels stand at fixed places of the whole card.
	_frame.set_content_margin_all(0 if on_page else CONTENT_MARGIN)
	if on_page:
		_setup_page()
	else:
		_setup_face()
	_push_pointer()
	set_process(false)


func _setup_page() -> void:
	_face = ShaderMaterial.new()
	_face.shader = PAGE_SHADER
	RenderingServer.canvas_item_set_material(get_canvas_item(), _face.get_rid())
	var values: Dictionary[StringName, Variant] = {
		&"page": _page.page, &"border": _page.border, &"ribbon": _page.ribbon, &"gem": _page.gem,
		&"glint_color": _page.glint, &"trail_color": _page.glint_trail,
		&"selected_color": CardFaceLook.get_default().selected_color,
	}
	for key: StringName in values:
		_face.set_shader_parameter(key, values[key])
	_name_label.add_theme_color_override(&"font_color", _page.name_color)
	_cost_label.add_theme_color_override(&"font_color", _page.cost_color)
	_cost_label.add_theme_color_override(&"font_outline_color", _page.cost_outline_color)
	_cost_label.add_theme_constant_override(&"outline_size", _page.cost_outline)
	_rules_label.add_theme_color_override(&"default_color", _page.rules_color)


## The card's own values on its spell page: the kind's symbol, the rarity's metal, studs and light, the art.
func _refresh_page_style() -> void:
	# The editor cannot run the effect scripts that tell a card's kind: a sample attack card.
	var role: CardKindPalette.Role = CardKindPalette.Role.ATTACK if _is_editor_stand_in() else CardKindPalette.role_of(card)
	var symbol: Texture2D = CardKindSymbols.get_default().symbol_of(role)
	var studs: Texture2D = _page.studs_of(card.rarity)
	var metal: Array[Color] = _page.metal_of(card.rarity)
	var ribbon: Array[Color] = _page.ribbon_colors_of(role)
	var legendary: bool = card.rarity == CardData.Rarity.LEGENDARY
	var values: Dictionary[StringName, Variant] = {
		&"ribbon_left": ribbon[0], &"ribbon_right": ribbon[-1],
		&"art": card.art if card.art != null else _page.placeholder_of(role),
		&"kind": symbol, &"has_kind": symbol != null, &"studs": studs, &"has_studs": studs != null,
		&"metal_base": metal[0], &"metal_light": metal[1],
		&"flows": card.hexed or legendary,
		&"flow": PackedColorArray(_page.hexed_flow if card.hexed else _page.legendary_flow),
		&"flow_speed": 10.0 if card.hexed else 5.0, &"flow_bands": 16.0 if card.hexed else 24.0,
		&"glints": 0, &"selected": selected,
	}
	if not card.hexed and card.rarity >= CardData.Rarity.RARE:
		values[&"glints"] = 3 if legendary else 1
		values[&"glint_step"] = 5.0 if legendary else 8.0
		values[&"glint_period"] = _page.legendary_glint_period if legendary else _page.rare_glint_period
	for key: StringName in values:
		_face.set_shader_parameter(key, values[key])


## The face shader's own material, with the look's numbers ([CardFaceLook], [HexedLook]); the card's own values are set
## by [method _refresh_style] and the layout by [method _update_layout].
func _setup_face() -> void:
	var look: CardFaceLook = CardFaceLook.get_default()
	var hex: HexedLook = HexedLook.get_default()
	_face = ShaderMaterial.new()
	_face.shader = FACE_SHADER
	# Set on the canvas item, not the `material` property, so the editor never saves it into the scenes that instance
	# a card.
	RenderingServer.canvas_item_set_material(get_canvas_item(), _face.get_rid())
	var values: Dictionary[StringName, Variant] = {
		&"radius_px": look.corner_radius, &"frame_px": look.frame_width, &"body_stars": look.body_stars,
		&"selected_color": look.selected_color, &"gem_color": look.gem_color,
		&"banner_darkness": look.banner_darkness, &"text_panel_darkness": look.text_panel_darkness,
		&"sky_color": look.sky_color, &"emblem_color": look.emblem_color, &"moon_color": look.moon_color,
		&"glitter_strength": look.glitter, &"glare_strength": look.glare,
		&"idle_drift": look.idle_drift, &"idle_speed": look.idle_speed,
		&"hex_purple": hex.purple, &"hex_gold": hex.gold, &"hex_highlight": hex.highlight,
		&"hex_flow_speed": hex.flow_speed, &"hex_flow_cycles": float(hex.flow_cycles),
		&"hex_sweep_period": hex.sweep_period, &"hex_sweep_width": hex.sweep_width,
		&"hex_sweep_strength": hex.sweep_strength,
	}
	for key: StringName in values:
		_face.set_shader_parameter(key, values[key])


## Tells the face where the labels sit: the name banner, the art window, the text panel and the cost gem.
func _update_layout() -> void:
	if _face == null or _page != null or not is_inside_tree():
		return
	_face.set_shader_parameter(&"rect_size", size)
	_face.set_shader_parameter(&"name_rect", _rect_vec(_rect_in_card(_header)))
	# A card with a lot of text may have no art strip at all (_fit_art): no window then.
	_face.set_shader_parameter(&"art_rect", _rect_vec(_rect_in_card(_art)) if _art.visible else Vector4(-100, -100, 0, 0))
	_face.set_shader_parameter(&"text_rect", _rect_vec(_rect_in_card(_rules_label)))
	_face.set_shader_parameter(&"divider_y", 0.0)
	var cost: Rect2 = _rect_in_card(_cost_label)
	var radius: float = 0.0 if _cost_label.text.is_empty() else minf(cost.size.x, _header.size.y) * 0.5 - 1.0
	_face.set_shader_parameter(&"cost_gem", Vector3(cost.get_center().x, cost.get_center().y, radius))


## [param part]'s rect in the card's own coordinates (the content is laid out by containers: no rotation or scale).
func _rect_in_card(part: Control) -> Rect2:
	var origin: Vector2 = Vector2.ZERO
	var node: Control = part
	while node != null and node != self:
		origin += node.position
		node = node.get_parent_control()
	return Rect2(origin, part.size)


static func _rect_vec(rect: Rect2) -> Vector4:
	return Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y)


## The face follows the pointer while hovered and eases its foil and glare in and out; idle otherwise.
func _process(delta: float) -> void:
	var target: float = 1.0 if _hovered else 0.0
	_hover_amount = move_toward(_hover_amount, target, delta / CardFaceLook.get_default().hover_ease)
	if _hovered and not _pointer_pinned and not _is_touch() and not Engine.is_editor_hint() and size.x > 0.0:
		var local: Vector2 = get_local_mouse_position() / size
		_pointer = _pointer.lerp(local.clamp(Vector2.ZERO, Vector2.ONE), minf(1.0, delta * 18.0))
	_push_pointer()
	if not _hovered and _hover_amount <= 0.0:
		set_process(false)


func _push_pointer() -> void:
	if _face == null or _page != null:
		return
	_face.set_shader_parameter(&"pointer", _pointer)
	_face.set_shader_parameter(&"hover", _hover_amount)


## The parasite overlay of a spored card: a sickly tint and rim over the whole card, and spore blobs clustered on
## the art and along the edges (a fixed pattern, so it does not flicker between redraws).
func _draw_spores() -> void:
	var margin: float = _frame.get_margin(SIDE_LEFT) if _frame != null else 0.0
	var area := Rect2(-Vector2(margin, margin), _spore_overlay.size + Vector2(margin, margin) * 2.0)
	var tint := StyleBoxFlat.new()
	tint.bg_color = spore_tint
	tint.border_color = spore_core_color
	tint.set_border_width_all(2)
	tint.set_corner_radius_all(int(CardFaceLook.get_default().corner_radius))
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
		# The cost and the kind of a spell page stay readable (the blob's satellites reach 2.3 radii out).
		if _page != null and PAGE_RIBBON.grow(radius * 2.3).has_point(point - area.position):
			continue
		_spore_overlay.draw_circle(point, radius, spore_blob_color)
		_spore_overlay.draw_circle(point + Vector2(radius * 0.2, -radius * 0.2), radius * 0.45, spore_core_color)
		for j: int in 2:
			var offset := Vector2.from_angle(rng.randf() * TAU) * radius * rng.randf_range(1.3, 2.0)
			_spore_overlay.draw_circle(point + offset, radius * 0.3, spore_blob_color)
