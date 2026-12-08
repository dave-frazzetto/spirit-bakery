class_name OrdersBoardPanel
extends BakeryPanel
## The kitchen's orders board (PRD bakery-day-loop FR-5): today's orders in board order (the order the shop fills
## them), each an [OrderCard] with its reward and an ingredient check against the pantry. View only; opening it
## marks the board as seen today (GameState.orders_board_seen_today).

const CARD_SCENE: PackedScene = preload("res://features/bakery/order_card.tscn")

## Night configuration (slots in a night, for the total line).
@export var night_config: NightConfig = preload("res://data/night_shift/night_config.tres")
## Total line: orders, slots needed, night slots, Obols.
@export var total_format: String = "%d orders: %d of %d night slots, %d Obols in all"

## Tallest the order list grows before it scrolls.
@export var max_list_height: float = 640.0

## One card per order, in board order (read by tests).
var cards: Array[OrderCard] = []

@onready var _list: VBoxContainer = %OrderList
@onready var _scroll: ScrollContainer = %Scroll
@onready var _empty_note: Label = %EmptyNote
@onready var _total_label: Label = %TotalLabel


func open() -> void:
	GameState.orders_board_seen_today = true
	super.open()


func _refresh() -> void:
	if not is_node_ready():
		return
	for child: Node in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	cards.clear()
	var slots: int = 0
	var reward: int = 0
	for i: int in GameState.current_orders.size():
		var order: CustomerOrder = GameState.current_orders[i]
		var card: OrderCard = CARD_SCENE.instantiate() as OrderCard
		var event: ShopCustomer = _event_for(i)
		var event_index: int = GameState.shop_customers.find(event)
		card.setup(order, GameState.ingredients, event, event != null and event_index < GameState.shop_cursor)
		_list.add_child(card)
		cards.append(card)
		slots += order.slots_needed()
		reward += order.reward
	_empty_note.visible = cards.is_empty()
	_total_label.visible = not cards.is_empty()
	_total_label.text = total_format % [cards.size(), slots, night_config.total_slots, reward]
	_fit_list.call_deferred()


## The list is as tall as its cards, up to [member max_list_height] (then it scrolls).
func _fit_list() -> void:
	if is_instance_valid(_scroll):
		_scroll.custom_minimum_size.y = minf(_list.get_combined_minimum_size().y, max_list_height)


## Today's shop event for order [param index], or null while the shop is closed.
func _event_for(index: int) -> ShopCustomer:
	if not GameState.shop_open:
		return null
	for event: ShopCustomer in GameState.shop_customers:
		if event.kind == ShopCustomer.Kind.ORDER and event.order_index == index:
			return event
	return null
