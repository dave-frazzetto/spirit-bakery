class_name HandCard
extends Control
## One card in the hand. Wraps a [CardView]; reports a press (start of a drag), a double click (play), the
## hover starting and ending, and a sacrifice request (right click, or the skull button that shows at the
## bottom right while hovered) upward. It never acts on the card. Hovering lifts the card; the scene can
## put a link hint above it ([method show_link_hint]) and allow the skull ([method set_sacrifice_available]).
## Touch mode ([InputMode]) has no hover and the card reports no presses: the combat scene reads the finger itself
## (overlapping cards are picked in tree order, not in the order they are drawn) and selects the tapped card, which
## then looks hovered and grows to be readable ([method set_touch_selected]); a long press opens the card inspector
## (CardView).

signal pressed(hand_card: HandCard)
signal double_clicked(hand_card: HandCard)
## The pointer entered ([param hovered] true) or left the card (its skull button counts as the card).
signal hover_changed(hand_card: HandCard, hovered: bool)
## Right click on the card or a click on its skull button.
signal sacrifice_requested(hand_card: HandCard)

## How far (pixels) the card lifts while hovered.
@export_range(0, 100) var hover_lift: float = 36.0
## How far (pixels) the card lifts while it is dragged (the aim arrow leaves from it).
@export_range(0, 200) var drag_lift: float = 48.0
## Tint of the card while it is dragged (above 1 brightens).
@export var drag_tint: Color = Color(1.18, 1.18, 1.1)
## How far (pixels) below the card's top edge the aim arrow starts (negative: above it, so the arrow's origin dot
## sits on the edge and leaves the card's name readable).
@export_range(-60, 100) var drag_arrow_inset: float = -4.0

@onready var _view: CardView = %CardView
@onready var _sacrifice_button: Button = %SacrificeButton
@onready var _link_hint: Label = %LinkHint

## Position in the hand (kept up to date by the combat scene).
var index: int = -1
var card: CardData

var _hovered: bool = false
var _dragging: bool = false
var _sacrifice_available: bool = false
## The pointer is over the card body / over the skull button (moving between them is not a hover end).
var _over_view: bool = false
var _over_button: bool = false
## Touch mode: the scene selected this card (a tap).
var _touch_selected: bool = false


func _ready() -> void:
	custom_minimum_size = CardView.SIZE
	_view.clicked.connect(func(_v: CardView) -> void:
		if not InputMode.is_touch():
			pressed.emit(self))
	_view.double_clicked.connect(func(_v: CardView) -> void:
		if not InputMode.is_touch():
			double_clicked.emit(self))
	_view.hovered_changed.connect(func(_v: CardView, over: bool) -> void:
		_over_view = over
		_settle_hover.call_deferred())
	_sacrifice_button.mouse_entered.connect(func() -> void:
		if InputMode.is_touch():
			return
		_over_button = true
		_settle_hover.call_deferred())
	_sacrifice_button.mouse_exited.connect(func() -> void:
		if InputMode.is_touch():
			return
		_over_button = false
		_settle_hover.call_deferred())
	_view.gui_input.connect(_on_view_gui_input)
	_sacrifice_button.pressed.connect(func() -> void: sacrifice_requested.emit(self))
	_sacrifice_button.visible = false
	_link_hint.visible = false
	_view.card = card


func bind(hand_index: int, data: CardData) -> void:
	index = hand_index
	card = data
	if is_node_ready():
		_view.card = data


## The live cost and numbers of the fight on the card (see [member CardView.cost_override], [member CardView.live_info]).
func set_live(cost: int, info: Dictionary) -> void:
	if _view.cost_override == cost and _view.live_info == info:
		return
	_view.cost_override = cost
	_view.live_info = info


## Dimmed look for cards that cannot be afforded right now.
func set_affordable(affordable: bool) -> void:
	_view.dimmed = not affordable


## While the card is dragged it stays in its slot, lifted and brightened; the scene's aim arrow leaves from it.
func set_dragging(dragging: bool) -> void:
	_dragging = dragging
	_refresh_lift()


## Where the aim arrow leaves the card (global pixels): the top centre of the (lifted) card.
func get_arrow_origin() -> Vector2:
	var rect: Rect2 = _view.get_global_rect()
	return Vector2(rect.get_center().x, rect.position.y + drag_arrow_inset)


func is_hovered() -> bool:
	return _hovered


## Whether the skull button may show while the card is hovered (the scene says when sacrificing is allowed).
func set_sacrifice_available(available: bool) -> void:
	_sacrifice_available = available
	_sacrifice_button.visible = _hovered and available


func is_sacrifice_button_visible() -> bool:
	return _sacrifice_button.visible


## The hover link preview above the card ("EXTENDS", "BREAKS", ...) in [param color].
func show_link_hint(text: String, color: Color) -> void:
	_link_hint.text = text
	_link_hint.add_theme_color_override(&"font_color", color)
	_link_hint.visible = true


func clear_link_hint() -> void:
	_link_hint.visible = false
	_link_hint.text = ""


## The link hint shown above the card ("" when none; tests read this).
func get_link_hint() -> String:
	return _link_hint.text if _link_hint.visible else ""


## Whether the card takes the pointer at all. The scene turns it off for the cards overlapping a hovered card
## in a squeezed hand: controls are picked by tree order, not z_index, so the later card would otherwise steal
## the hovered card's right edge (and its skull button).
func set_pointer_enabled(enabled: bool) -> void:
	_view.mouse_filter = Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE


## Touch mode's hover: the tapped card is selected (lifted, grown from its bottom edge so it is readable, link hint
## and skull button as when hovered). False puts it back.
func set_touch_selected(selected: bool) -> void:
	_touch_selected = selected
	simulate_hover(selected)
	_refresh_lift()


func is_touch_selected() -> bool:
	return _touch_selected


## The card's on-screen rect (global pixels, grown while selected).
func get_card_rect() -> Rect2:
	return _view.get_global_rect()


## True when [param point] (global pixels) is on the visible skull button.
func is_on_sacrifice_button(point: Vector2) -> bool:
	return _sacrifice_button.is_visible_in_tree() and _sacrifice_button.get_global_rect().has_point(point)


## Test hook: acts as if the pointer entered or left the card.
func simulate_hover(hovered: bool) -> void:
	_over_view = hovered
	_over_button = false
	_set_hovered(hovered)


func _on_view_gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	# A double right click is two presses, the second flagged double_click: only the first sacrifices.
	if mb != null and mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed and not mb.double_click:
		_view.accept_event()
		sacrifice_requested.emit(self)


## Deferred so leaving the card for its skull button (exit then enter in the same frame) keeps the hover.
func _settle_hover() -> void:
	_set_hovered(_over_view or _over_button)


func _set_hovered(hovered: bool) -> void:
	if hovered == _hovered:
		return
	_hovered = hovered
	_refresh_lift()
	_sacrifice_button.visible = hovered and _sacrifice_available
	if not hovered:
		clear_link_hint()
	hover_changed.emit(self, hovered)


func _refresh_lift() -> void:
	var grow: float = InputMode.settings.selected_card_scale if _touch_selected and not _dragging else 1.0
	_view.pivot_offset = Vector2(_view.size.x * 0.5, _view.size.y)
	_view.scale = Vector2.ONE * grow
	z_index = 6 if _dragging or _touch_selected else (5 if _hovered else 0)
	_view.position.y = -drag_lift if _dragging else (-hover_lift if _hovered else 0.0)
	modulate = drag_tint if _dragging else Color.WHITE
