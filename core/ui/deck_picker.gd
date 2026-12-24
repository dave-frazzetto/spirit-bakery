class_name DeckPicker
extends PanelContainer
## Shared deck-picker component (SDD 8.4): shows a list of cards and reports
## which one the player clicked. It never changes the deck; the owning scene
## decides what a pick means (heal, merge slot, removal, reward).

signal card_picked(index: int, card: CardData)

const CARD_VIEW_SCENE: PackedScene = preload("res://core/ui/card_view.tscn")

## Title shown above the cards.
@export var title: String = "Pick a card":
	set(value):
		title = value
		if is_node_ready():
			_title_label.text = title
## Number of cards per row.
@export_range(1, 12) var columns: int = 6:
	set(value):
		columns = value
		if is_node_ready():
			_grid.columns = columns

## Size of the cards: 1 is [constant CardView.SIZE]; more grows the whole card (text too), as in a reward offer.
@export_range(0.5, 2.0, 0.05) var card_scale: float = 1.0

@onready var _title_label: Label = %TitleLabel
@onready var _grid: GridContainer = %Grid

var _cards: Array[CardData] = []
var _views: Array[CardView] = []
## Indices that cannot be picked (shown dimmed).
var _disabled: Dictionary[int, bool] = {}
## Why a disabled index cannot be picked (its tooltip), by index.
var _reasons: Dictionary[int, String] = {}


func _ready() -> void:
	_title_label.text = title
	_grid.columns = columns
	_rebuild()


## Shows [param cards]. Indices in [param disabled_indices] are dimmed and not pickable; [param reasons] (index ->
## text) says why on hover and on a touch long press ([member CardView.blocked_reason]).
func set_cards(cards: Array[CardData], disabled_indices: Array[int] = [], reasons: Dictionary[int, String] = {}) -> void:
	_cards = cards.duplicate()
	_disabled.clear()
	for i: int in disabled_indices:
		_disabled[i] = true
	_reasons = reasons.duplicate()
	if is_node_ready():
		_rebuild()


func _rebuild() -> void:
	for view: CardView in _views:
		var holder: Node = view.get_parent()
		_grid.remove_child(holder)
		holder.queue_free()
	_views.clear()
	for i: int in _cards.size():
		var view: CardView = CARD_VIEW_SCENE.instantiate()
		view.card = _cards[i]
		view.dimmed = _disabled.has(i)
		if _disabled.has(i):
			view.blocked_reason = _reasons.get(i, "")
		view.clicked.connect(_on_card_clicked.bind(i))
		_grid.add_child(wrap_scaled(view, card_scale))
		_views.append(view)


## Highlights the given indices as selected.
func set_selected(indices: Array[int]) -> void:
	for i: int in _views.size():
		_views[i].selected = indices.has(i)


func get_card_count() -> int:
	return _cards.size()


## Programmatic pick, used by automated tests. Respects disabled indices.
func pick(index: int) -> void:
	if index < 0 or index >= _cards.size() or _disabled.has(index):
		return
	card_picked.emit(index, _cards[index])


func _on_card_clicked(_view: CardView, index: int) -> void:
	pick(index)


## Puts [param view] in a holder that takes [param factor] times the card's size and draws the card scaled to fit
## (text included), so a bigger card lays out like one control. Returns the holder to add to the layout.
static func wrap_scaled(view: CardView, factor: float) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = CardView.SIZE * factor
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(view)
	view.position = Vector2.ZERO
	view.size = CardView.SIZE
	view.scale = Vector2(factor, factor)
	return holder
