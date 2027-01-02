extends Control
## The Grimoire (main menu > Grimoire): browse every card in the game. Shows the cards of [member cards_dir] in a
## scrolling grid, filtered and sorted by a [GrimoireQuery] (search text, school, kind, rarity, sort). Clicking a
## card shows it large in the side panel with its flavour text and keyword explanations ([KeywordGlossary]);
## hovering still shows the keyword tooltip, and in touch mode a tap selects and a long press opens the inspector.
## Back (or Esc) returns to the main menu. Read-only: it never changes a card or the deck.

const CARD_VIEW_SCENE: PackedScene = preload("res://core/ui/card_view.tscn")
const SORT_NAMES: PackedStringArray = ["Cost", "Name", "School", "Rarity"]
const RARITY_NAMES: PackedStringArray = ["Common", "Uncommon", "Rare", "Legendary"]
## The kind filter, single kinds first.
const KIND_ROLES: Array[CardKindPalette.Role] = [CardKindPalette.Role.ATTACK, CardKindPalette.Role.DEFENSE,
		CardKindPalette.Role.UTILITY, CardKindPalette.Role.SPENDER, CardKindPalette.Role.LINK,
		CardKindPalette.Role.ATTACK_DEFENSE, CardKindPalette.Role.ATTACK_UTILITY, CardKindPalette.Role.DEFENSE_UTILITY]

## Folder whose CardData .tres files are the cards shown.
@export_dir var cards_dir: String = "res://data/cards"
## Scale of the card in the detail panel.
@export_range(1.0, 3.0, 0.05) var detail_card_scale: float = 1.55
## Colours of the keyword names / explanations in the detail panel.
@export var keyword_color: Color = Color(1.0, 0.8235294, 0.24705882)
@export var keyword_description_color: Color = Color(0.9607843, 0.8509804, 0.65882355)

@onready var _back_button: Button = %BackButton
@onready var _count_label: Label = %CountLabel
@onready var _search_edit: LineEdit = %SearchEdit
@onready var _school_option: OptionButton = %SchoolOption
@onready var _kind_option: OptionButton = %KindOption
@onready var _rarity_option: OptionButton = %RarityOption
@onready var _sort_option: OptionButton = %SortOption
@onready var _flow: HFlowContainer = %CardFlow
@onready var _scroll: ScrollContainer = %Scroll
@onready var _empty_label: Label = %EmptyLabel
@onready var _detail_hint: Label = %DetailHint
@onready var _detail_content: VBoxContainer = %DetailContent
@onready var _card_holder: Control = %CardHolder
@onready var _detail_name: Label = %DetailName
@onready var _detail_kind: CardKindLine = %DetailKind
@onready var _detail_meta: Label = %DetailMeta
@onready var _detail_flavor: Label = %DetailFlavor
@onready var _keywords: VBoxContainer = %Keywords

var _query := GrimoireQuery.new()
var _all_cards: Array[CardData] = []
var _views: Array[CardView] = []
var _selected: CardData
var _detail_view: CardView


func _ready() -> void:
	_all_cards = GrimoireQuery.load_cards(cards_dir)
	var schools: PackedStringArray = _enum_names(CardData.School)
	schools[CardData.School.NONE] = "Basic"
	# Oni is not playable yet and her cards (data/cards/oni) are not listed, so her school is not a filter.
	schools.resize(CardData.School.ONI)
	_fill_option(_school_option, "Any school", schools)
	_fill_option(_kind_option, "Any kind", _kind_names())
	for i: int in KIND_ROLES.size():
		_kind_option.set_item_id(i + 1, KIND_ROLES[i])
	_fill_option(_rarity_option, "Any rarity", RARITY_NAMES)
	for i: int in SORT_NAMES.size():
		_sort_option.add_item("Sort: %s" % SORT_NAMES[i], i)
	_back_button.pressed.connect(go_back)
	_search_edit.text_changed.connect(func(value: String) -> void:
		_query.text = value
		_rebuild())
	_school_option.item_selected.connect(func(index: int) -> void: _set_filter(&"school", _school_option, index))
	_kind_option.item_selected.connect(func(index: int) -> void: _set_filter(&"kind", _kind_option, index))
	_rarity_option.item_selected.connect(func(index: int) -> void: _set_filter(&"rarity", _rarity_option, index))
	_sort_option.item_selected.connect(func(index: int) -> void:
		_query.sort = _sort_option.get_item_id(index) as GrimoireQuery.Sort
		_rebuild())
	_detail_view = CARD_VIEW_SCENE.instantiate() as CardView
	_detail_view.show_keyword_tooltip = false
	_detail_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_holder.add_child(_detail_view)
	_card_holder.custom_minimum_size = CardView.SIZE * detail_card_scale
	_rebuild()
	_show_detail(null)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		go_back()


func go_back() -> void:
	SceneRouter.goto(&"main_menu")


## The cards currently shown, in order (tests and screenshots).
func get_shown_cards() -> Array[CardData]:
	var out: Array[CardData] = []
	for view: CardView in _views:
		out.append(view.card)
	return out


## Shows [param card] in the detail panel and highlights it in the grid (null clears the panel).
func select_card(card: CardData) -> void:
	_selected = card
	for view: CardView in _views:
		view.selected = view.card == card
	_show_detail(card)


func _set_filter(property: StringName, option: OptionButton, index: int) -> void:
	_query.set(property, option.get_item_id(index))
	_rebuild()


func _rebuild() -> void:
	for view: CardView in _views:
		_flow.remove_child(view)
		view.queue_free()
	_views.clear()
	var shown: Array[CardData] = _query.apply(_all_cards)
	for card: CardData in shown:
		var view: CardView = CARD_VIEW_SCENE.instantiate() as CardView
		view.card = card
		view.selected = card == _selected
		view.clicked.connect(func(v: CardView) -> void: select_card(v.card))
		_flow.add_child(view)
		_views.append(view)
	_count_label.text = "%d / %d cards" % [shown.size(), _all_cards.size()]
	_empty_label.visible = shown.is_empty()
	_scroll.scroll_vertical = 0


func _show_detail(card: CardData) -> void:
	_detail_hint.visible = card == null
	_detail_content.visible = card != null
	if card == null:
		return
	_detail_view.card = card
	_detail_view.scale = Vector2.ONE * detail_card_scale
	# Outside a container a card keeps any size its text once asked for: pin it to the card size.
	_detail_view.position = Vector2.ZERO
	_detail_view.size = CardView.SIZE
	_detail_view.set_deferred(&"size", CardView.SIZE)
	_detail_name.text = card.display_name
	var school: String = "Basic card" if card.school == CardData.School.NONE \
		else "%s school" % _enum_names(CardData.School)[card.school]
	var cost_part: String = "" if card.wildcard else "Cost %s  ·  " % ("X+1" if card.dynamic_cost else str(card.cost))
	_detail_meta.text = "%s%s  ·  %s" % [cost_part, RARITY_NAMES[card.rarity], school]
	_detail_kind.show_card(card)
	_detail_flavor.text = card.description
	_detail_flavor.visible = not card.description.is_empty()
	for child: Node in _keywords.get_children():
		_keywords.remove_child(child)
		child.queue_free()
	for entry: KeywordEntry in KeywordGlossary.get_default().entries_for(card):
		var name_label := Label.new()
		name_label.text = entry.keyword
		name_label.theme_type_variation = TextStyle.label_type(TextStyle.Role.BODY, TextStyle.Face.BOLD)
		name_label.add_theme_color_override(&"font_color", keyword_color)
		_keywords.add_child(name_label)
		var description := Label.new()
		description.text = entry.description
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		description.add_theme_color_override(&"font_color", keyword_description_color)
		_keywords.add_child(description)


## Fills [param option] with an "any" entry (id [constant GrimoireQuery.ANY]) and one entry per name (id = index).
func _fill_option(option: OptionButton, any_text: String, names: PackedStringArray) -> void:
	option.clear()
	option.add_item(any_text)
	# add_item reads -1 as "number it for me", which would be the first real entry.
	option.set_item_id(0, GrimoireQuery.ANY)
	for i: int in names.size():
		option.add_item(names[i], i)


## "LULLABY" -> "Lullaby", in enum value order (the enums here count up from 0).
func _enum_names(enum_dict: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = []
	for key: String in enum_dict.keys():
		out.append(key.capitalize())
	return out


## One entry per kind a symbol tells; the Spore, a curse, shows only under "Any kind".
func _kind_names() -> PackedStringArray:
	var out: PackedStringArray = []
	for role: CardKindPalette.Role in KIND_ROLES:
		out.append(CardKindPalette.get_default().name_of_role(role))
	return out
