class_name CardInspector
extends CanvasLayer
## Touch mode's answer to hovering a card: a long press on any [CardView] opens this full-screen view of the card,
## big enough to read on a phone, with the keyword explanations beside it ([KeywordGlossary]). The next tap
## anywhere closes it and does nothing else (the dim backdrop takes it). Opened by [method InputMode.inspect_card].

signal closed

const CARD_SCENE: PackedScene = preload("res://core/ui/card_view.tscn")

## Colour of the keyword names / the explanations.
@export var keyword_color: Color = Color(1.0, 0.8235294, 0.24705882)
@export var description_color: Color = Color(0.9607843, 0.8509804, 0.65882355)
## Width of the keyword column (pixels, 1920x1080 space).
@export_range(200, 1200) var keyword_column_width: float = 720.0

@onready var _backdrop: ColorRect = %Backdrop
@onready var _card_holder: Control = %CardHolder
@onready var _keywords: VBoxContainer = %Keywords
@onready var _keyword_panel: PanelContainer = %KeywordPanel

var _card_view: CardView


func _ready() -> void:
	visible = false
	_backdrop.gui_input.connect(_on_backdrop_input)
	_card_view = CARD_SCENE.instantiate() as CardView
	_card_view.show_keyword_tooltip = false
	_card_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_holder.add_child(_card_view)


func open(card: CardData, settings: TouchSettings, live_info: Dictionary = {}) -> void:
	var scale_factor: float = settings.inspector_card_scale if settings != null else 2.5
	_card_view.live_info = live_info
	_card_view.card = card
	_card_view.scale = Vector2.ONE * scale_factor
	_card_view.position = Vector2.ZERO
	# Outside a container a card keeps any size its text once asked for: pin it to the card size.
	_card_view.size = CardView.SIZE
	_card_view.set_deferred(&"size", CardView.SIZE)
	_card_holder.custom_minimum_size = CardView.SIZE * scale_factor
	for child: Node in _keywords.get_children():
		_keywords.remove_child(child)
		child.queue_free()
	var entries: Array[KeywordEntry] = KeywordGlossary.get_default().entries_for(card, live_info)
	var full_text: KeywordEntry = _card_view.full_text_entry()
	if full_text != null:
		entries.push_front(full_text)
	var on_page: bool = CardFaceLook.get_default().page_of(card) != null
	_keyword_panel.visible = on_page or not entries.is_empty()
	if on_page:
		var kind_line: CardKindLine = CardKindLine.create()
		_keywords.add_child(kind_line)
		kind_line.show_card(card, true, TextStyle.current().touch_scale)
		kind_line.custom_minimum_size.x = keyword_column_width
	for entry: KeywordEntry in entries:
		var name_label := Label.new()
		name_label.text = entry.keyword
		name_label.theme_type_variation = TextStyle.label_type(TextStyle.Role.BODY, TextStyle.Face.BOLD)
		name_label.add_theme_font_size_override(&"font_size", TextStyle.touch_px(TextStyle.Role.BODY))
		name_label.add_theme_color_override(&"font_color", keyword_color)
		_keywords.add_child(name_label)
		var description := Label.new()
		description.text = entry.description
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		description.custom_minimum_size.x = keyword_column_width
		description.add_theme_font_size_override(&"font_size", TextStyle.touch_px(TextStyle.Role.SMALL))
		description.add_theme_color_override(&"font_color", description_color)
		_keywords.add_child(description)
	visible = true


func is_open() -> bool:
	return visible


func get_card() -> CardData:
	return _card_view.card if visible else null


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func _on_backdrop_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		_backdrop.accept_event()
		InputMode.consume_gesture()
		close()
