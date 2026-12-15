class_name HexesBook
extends VBoxContainer
## The spell book's Hexes page (PRD hexed-cards): the Obols at hand, the price of the next hex and every copy of the
## permanent deck ([member GameState.deck]) as a small card, copies of one card side by side (the hexed ones last, with
## their shiny border). Picking a copy shows it on the [HexesStage]. Presentation only: the page never hexes; the
## panel does it through [CardHexes]. Follows EventBus.deck_changed and obols_changed.

## A copy was picked: its index in [member GameState.deck].
signal copy_selected(deck_index: int)

const CARD_VIEW_SCENE: PackedScene = preload("res://core/ui/card_view.tscn")

## Text of the Obols line; %d is the Obols at hand.
@export var obols_format: String = "%d Obols to spend"
## The price line; %d is the Obols the next hex costs.
@export var price_format: String = "Next hex: %d Obols"
## Size of a copy, as a fraction of [constant CardView.SIZE].
@export_range(0.2, 1.0, 0.01) var card_scale: float = 0.42
@export_range(1, 8) var columns: int = 4

var _selected: int = -1
## Deck index of each card shown, in display order.
var _shown: Array[int] = []
var _views: Dictionary[int, CardView] = {}

@onready var _obols_label: Label = %ObolsLabel
@onready var _price_label: Label = %PriceLabel
@onready var _grid: GridContainer = %Grid
@onready var _empty_label: Label = %EmptyLabel


func _ready() -> void:
	_grid.columns = columns
	EventBus.obols_changed.connect(func(_obols: int) -> void: refresh())
	EventBus.deck_changed.connect(refresh)
	refresh()


## Opens on the first copy that can still be hexed (else the first copy), as the book opens.
func reset() -> void:
	_selected = -1
	refresh()
	for index: int in _shown:
		if CardHexes.is_hexable(GameState.deck[index]) and not GameState.deck[index].hexed:
			select(index)
			return
	if not _shown.is_empty():
		select(_shown[0])


## Picks copy [param deck_index] of the deck.
func select(deck_index: int) -> void:
	if deck_index < 0 or deck_index >= GameState.deck.size():
		return
	_selected = deck_index
	_mark_selected()
	copy_selected.emit(deck_index)


func selected_index() -> int:
	return _selected


## Deck indices of the copies shown, in display order (read by checks and screenshots).
func shown_indices() -> Array[int]:
	return _shown.duplicate()


func card_view(deck_index: int) -> CardView:
	return _views.get(deck_index, null)


func refresh() -> void:
	if not is_node_ready():
		return
	_obols_label.text = obols_format % GameState.obols
	_price_label.text = price_format % CardHexes.next_price(GameState.deck)
	for child: Node in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	_views.clear()
	_shown = display_order(GameState.deck)
	for index: int in _shown:
		var view: CardView = CARD_VIEW_SCENE.instantiate() as CardView
		view.card = GameState.deck[index]
		view.show_keyword_tooltip = false
		view.clicked.connect(func(_v: CardView) -> void: select(index))
		_grid.add_child(DeckPicker.wrap_scaled(view, card_scale))
		_views[index] = view
	_empty_label.visible = _shown.is_empty()
	if _selected >= GameState.deck.size():
		_selected = -1
	_mark_selected()


## The deck indices grouped by card: copies of one card together (groups in first-appearance order), the unhexed
## copies before the hexed ones. Static and node-free so it can be checked without the page.
static func display_order(deck: Array[CardData]) -> Array[int]:
	var group_order: Array[String] = []
	var groups: Dictionary[String, Array] = {}
	for i: int in deck.size():
		var card: CardData = deck[i]
		if card == null:
			continue
		var key: String = String(card.hexed_of) if card.hexed else String(CardHexes.card_id(card))
		if key.is_empty():
			key = card.display_name
		if not groups.has(key):
			groups[key] = []
			group_order.append(key)
		groups[key].append(i)
	var out: Array[int] = []
	for key: String in group_order:
		var plain: Array[int] = []
		var hexed: Array[int] = []
		for i: int in groups[key]:
			(hexed if deck[i].hexed else plain).append(i)
		out.append_array(plain)
		out.append_array(hexed)
	return out


func _mark_selected() -> void:
	for index: int in _views:
		_views[index].selected = index == _selected
