class_name ShopHud
extends Control
## The shop front's HUD: the shared [DayHud] (day, Obols, popularity, Go to sleep), the shop's status, the Close shop
## button of a running session and the small shift clock, the confirm before leaving mid-session, the
## espresso ticket rail, the session's end card, the controls hint, the speech bubbles, what the witch carries in each
## hand and the flying coins. Touch mode ([InputMode]) adds a stick and an interact button that press the same Input Map actions as the
## keys. Presents only; every press goes upward as a signal.

## Close shop was pressed.
signal close_shop_pressed
## The witch confirmed leaving mid-session (the shop closes).
signal leave_confirmed
## A ticket of the espresso ticket rail was picked (its index, oldest first).
signal ticket_picked(index: int)
## The ticket rail was closed without picking.
signal ticket_rail_closed
## The end card's Continue was pressed.
signal end_card_continued

@export var closed_title: String = "Closed"
@export_multiline var closed_text: String = "Bake in Pastry Time tonight to open the shop."
## Width the closed shop's sentence is broken to, so it stays clear of the controls' line at the bottom middle.
@export var closed_text_width: float = 320.0
@export var open_title: String = "Open"
@export var closed_colour: String = "Parasite red light"
@export var open_colour: String = "Green base"

@onready var _day_hud: DayHud = %DayHud
@onready var _title: Label = %StatusTitle
@onready var _status: Label = %StatusText
@onready var _close_shop: Button = %CloseShopButton
@onready var _bubbles: Control = %Bubbles
@onready var _coins: CoinShower = %Coins
@onready var _controls: WorldControls = %WorldControls
@onready var _leave_confirm: Control = %LeaveConfirm
@onready var _leave_button: Button = %LeaveButton
@onready var _stay_button: Button = %StayButton
@onready var _shift_clock: ShiftClock = %ShiftClock
@onready var _ticket_rail: TicketRail = %TicketRail
@onready var _end_card: SessionEndCard = %SessionEndCard
@onready var _hand_badges: Array[HeldItemBadge] = [%RightHand, %LeftHand]


func _ready() -> void:
	_close_shop.pressed.connect(func() -> void: close_shop_pressed.emit())
	_leave_button.pressed.connect(func() -> void:
		_leave_confirm.visible = false
		leave_confirmed.emit())
	_stay_button.pressed.connect(hide_leave_confirm)
	_ticket_rail.ticket_picked.connect(func(index: int) -> void: ticket_picked.emit(index))
	_ticket_rail.closed.connect(func() -> void: ticket_rail_closed.emit())
	_end_card.continued.connect(func() -> void: end_card_continued.emit())
	_close_shop.visible = false
	_leave_confirm.visible = false


## Closed shop: red title and [param text] (default: bake tonight first). No session buttons, no clock.
func show_closed(text: String = "") -> void:
	_title.text = closed_title
	_title.add_theme_color_override(&"font_color", PixelBatch.colour(closed_colour))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.x = closed_text_width
	_status.text = text if not text.is_empty() else closed_text
	_close_shop.visible = false
	_shift_clock.visible = false


## Open shop: green title, [param status] (the live session's text, set by the shop front) and Close shop.
func show_open(status: String) -> void:
	_title.text = open_title
	_title.add_theme_color_override(&"font_color", PixelBatch.colour(open_colour))
	_status.autowrap_mode = TextServer.AUTOWRAP_OFF
	_status.custom_minimum_size.x = 0.0
	_status.text = status
	_close_shop.visible = true


## Touch mode: what the interact button does now ("" hides it).
func set_interaction(verb: String) -> void:
	_controls.set_interaction(verb)


## The interaction prompt over the world: [param text] centred above [param screen_point] ("" hides it). It hangs
## above the bubbles so a guest's order never hides it.
func show_prompt(text: String, screen_point: Vector2) -> void:
	_controls.show_prompt(text, screen_point)


func prompt_text() -> String:
	return _controls.prompt_text()


## What the witch carries in [param hand] ([enum CafeSession.Hand]), floating beside her body.
func get_hand_badge(hand: int) -> HeldItemBadge:
	return _hand_badges[hand]


## The shift clock (shown while a session runs).
func get_shift_clock() -> ShiftClock:
	return _shift_clock


## Asks "Leaving closes the shop for today" (Leave emits [signal leave_confirmed], Stay closes it).
func show_leave_confirm() -> void:
	_leave_confirm.visible = true
	_stay_button.grab_focus.call_deferred()


func hide_leave_confirm() -> void:
	_leave_confirm.visible = false


func is_leave_confirm_shown() -> bool:
	return _leave_confirm.visible


## While a panel (ticket rail, confirm, end card) is up the touch stick and interact button stand aside.
func set_touch_controls_hidden(hidden: bool) -> void:
	_controls.set_touch_controls_hidden(hidden)


func get_ticket_rail() -> TicketRail:
	return _ticket_rail


func get_end_card() -> SessionEndCard:
	return _end_card


## A speech bubble over the world (the host places it).
func add_bubble(bubble: SpeechBubble) -> void:
	_bubbles.add_child(bubble)


## Draws the bubbles hanging higher on screen (further away) first, so nearer speakers' bubbles stay on top.
func sort_bubbles() -> void:
	var bubbles: Array[Control] = []
	for child: Node in _bubbles.get_children():
		if child is Control:
			bubbles.append(child as Control)
	bubbles.sort_custom(func(a: Control, b: Control) -> bool:
		return a.position.y + a.size.y < b.position.y + b.size.y)
	for i: int in bubbles.size():
		if bubbles[i].get_index() != i:
			_bubbles.move_child(bubbles[i], i)


## Coins for [param amount] Obols fly from [param from] (screen) to the Obols counter.
func pop_coins(from: Vector2, amount: int, speed: float = 1.0) -> void:
	_coins.burst(from, _day_hud.coin_global_center(), amount, speed)


func get_day_hud() -> DayHud:
	return _day_hud


func get_close_shop_button() -> Button:
	return _close_shop


func status_text() -> String:
	return _status.text


func title_text() -> String:
	return _title.text


func _unhandled_input(event: InputEvent) -> void:
	if _leave_confirm.visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		hide_leave_confirm()
