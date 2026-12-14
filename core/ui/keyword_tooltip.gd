class_name KeywordTooltip
extends CanvasLayer
## Box of keyword explanations shown beside a hovered card ([CardView]). It is a CanvasLayer so it draws above
## every other control (hand cards raised with z_index, other UI layers) and is never clipped or scaled by the
## containers the card sits in; it follows the anchor control's on-screen rect every frame. It never takes the
## mouse. Call [method show_entries] / [method hide_tooltip]; the owner hides it when the card goes away.

## Width of the box in pixels.
@export_range(120, 600) var box_width: float = 340.0
## Gap between the card and the box.
@export_range(0, 60) var gap: float = 10.0
## Minimum distance from the screen edges.
@export_range(0, 60) var screen_margin: float = 8.0
## Space between two keyword blocks.
@export_range(0, 40) var block_spacing: int = 8
## Colour of the keyword names.
@export var keyword_color: Color = Color(1.0, 0.82, 0.4)
## Colour of the explanations.
@export var description_color: Color = Color(0.9, 0.88, 0.95)
@export_range(8, 60) var keyword_font_size: int = 26
@export_range(8, 60) var description_font_size: int = 22
## Box background and border.
@export var background_color: Color = Color(0.08, 0.06, 0.11, 0.94)
@export var border_color: Color = Color(0.55, 0.45, 0.7, 0.9)
## Inner padding of the box.
@export_range(0, 40) var padding: int = 10
## Font of the keyword names (a bold variation; null = the theme font).
@export var keyword_font: Font

@onready var _panel: PanelContainer = %Panel
@onready var _blocks: VBoxContainer = %Blocks

var _anchor: Control


func _ready() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = background_color
	style.border_color = border_color
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(padding)
	_panel.add_theme_stylebox_override(&"panel", style)
	_blocks.add_theme_constant_override(&"separation", block_spacing)
	hide_tooltip()
	# Hover has no end when the card is not freed but the game menu covers it or the scene is swapped.
	EventBus.game_menu_opened.connect(hide_tooltip)
	EventBus.scene_changed.connect(func(_id: StringName) -> void: hide_tooltip())


## Shows [param entries] beside [param anchor] (nothing when the list is empty).
func show_entries(entries: Array[KeywordEntry], anchor: Control) -> void:
	if entries.is_empty() or anchor == null:
		hide_tooltip()
		return
	_anchor = anchor
	for child: Node in _blocks.get_children():
		_blocks.remove_child(child)
		child.queue_free()
	var text_width: float = box_width - 2.0 * padding
	for entry: KeywordEntry in entries:
		var block := VBoxContainer.new()
		block.mouse_filter = Control.MOUSE_FILTER_IGNORE
		block.add_theme_constant_override(&"separation", 1)
		var name_label := Label.new()
		name_label.text = entry.keyword
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if keyword_font != null:
			name_label.add_theme_font_override(&"font", keyword_font)
		name_label.add_theme_font_size_override(&"font_size", keyword_font_size)
		name_label.add_theme_color_override(&"font_color", keyword_color)
		block.add_child(name_label)
		var description_label := Label.new()
		description_label.text = entry.description
		description_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		description_label.custom_minimum_size.x = text_width
		description_label.add_theme_font_size_override(&"font_size", description_font_size)
		description_label.add_theme_color_override(&"font_color", description_color)
		block.add_child(description_label)
		_blocks.add_child(block)
	visible = true
	_place()


func hide_tooltip() -> void:
	visible = false
	_anchor = null


func _process(_delta: float) -> void:
	if not visible:
		return
	if _anchor == null or not is_instance_valid(_anchor) or not _anchor.is_visible_in_tree() \
			or (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not InputMode.is_touch()):
		# Touch mode: a finger's emulated mouse press is not a click away; the owner hides it on deselect.
		hide_tooltip()
		return
	_place()


## Puts the box right of the anchor's on-screen rect, or left of it when it would leave the screen; vertically
## aligned with the card's top and clamped into the screen.
func _place() -> void:
	_panel.size = Vector2(box_width, 0.0)
	_panel.reset_size()
	var box: Vector2 = Vector2(box_width, _panel.get_combined_minimum_size().y)
	_panel.size = box
	var card_rect: Rect2 = _anchor.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, _anchor.size)
	var screen: Rect2 = _anchor.get_viewport().get_visible_rect()
	var x: float = card_rect.end.x + gap
	if x + box.x > screen.end.x - screen_margin:
		x = card_rect.position.x - gap - box.x
	x = clampf(x, screen.position.x + screen_margin, maxf(screen.position.x + screen_margin, screen.end.x - screen_margin - box.x))
	var y: float = clampf(card_rect.position.y, screen.position.y + screen_margin,
			maxf(screen.position.y + screen_margin, screen.end.y - screen_margin - box.y))
	_panel.position = Vector2(x, y)
