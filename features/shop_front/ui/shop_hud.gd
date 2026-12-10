class_name ShopHud
extends Control
## The shop front's HUD: the shared [DayHud] (day, Obols, popularity, Go to sleep), the shop's status, the Close shop
## and fast-forward buttons of a running session, the confirm before leaving mid-session, the counter tray, the
## espresso ticket rail, the session's end card, the controls hint, the speech and order bubbles and the flying
## coins. Touch mode ([InputMode]) adds a stick and an interact button that press the same Input Map actions as the
## keys. Presents only; every press goes upward as a signal.

## The fast-forward button was pressed (order spirits: hurry; cafe: run the time out).
signal fast_forward_pressed
## Close shop was pressed.
signal close_shop_pressed
## The witch confirmed leaving mid-session (the shop closes).
signal leave_confirmed
## A counter tray slot was pressed.
signal pastry_picked(recipe_id: StringName)
## The counter tray was closed without picking.
signal tray_closed
## A ticket of the espresso ticket rail was picked (its index, oldest first).
signal ticket_picked(index: int)
## The ticket rail was closed without picking.
signal ticket_rail_closed
## The end card's Continue was pressed.
signal end_card_continued

@export_multiline var controls_hint: String = "WASD / arrows: move    E: interact"
## Added to the keyboard hint while the fast-forward button shows.
@export var fast_forward_hint: String = "    F: fast forward"
## The hint in touch mode (the buttons name themselves).
@export_multiline var touch_controls_hint: String = "Left thumb: move"
@export var closed_title: String = "Closed"
@export_multiline var closed_text: String = "Bake in Pastry Time tonight to open the shop."
@export var open_title: String = "Open"
@export var fast_forward_text: String = "Fast forward"
@export var finish_now_text: String = "Serve the orders now"
## The fast-forward button during the cafe: the hourglass empties at once.
@export var run_out_text: String = "Skip to closing time"
@export var closed_color: Color = Color(1.0, 0.55, 0.5)
@export var open_color: Color = Color(0.6, 1.0, 0.6)

@onready var _day_hud: DayHud = %DayHud
@onready var _title: Label = %StatusTitle
@onready var _status: Label = %StatusText
@onready var _fast_forward: Button = %FastForwardButton
@onready var _close_shop: Button = %CloseShopButton
@onready var _hint: Label = %HintLabel
@onready var _bubbles: Control = %Bubbles
@onready var _coins: CoinShower = %Coins
@onready var _stick: Control = %Stick
@onready var _interact_button: Button = %InteractButton
@onready var _touch_controls: TouchOnly = %TouchControls
@onready var _leave_confirm: Control = %LeaveConfirm
@onready var _leave_button: Button = %LeaveButton
@onready var _stay_button: Button = %StayButton
@onready var _tray: CounterTray = %CounterTray
@onready var _ticket_rail: TicketRail = %TicketRail
@onready var _end_card: SessionEndCard = %SessionEndCard
@onready var _world_prompt: Label = %WorldPrompt
@onready var _held_badge: HeldItemBadge = %HeldItemBadge


func _ready() -> void:
	_fast_forward.pressed.connect(func() -> void: fast_forward_pressed.emit())
	_close_shop.pressed.connect(func() -> void: close_shop_pressed.emit())
	_leave_button.pressed.connect(func() -> void:
		_leave_confirm.visible = false
		leave_confirmed.emit())
	_stay_button.pressed.connect(hide_leave_confirm)
	_tray.pastry_picked.connect(func(id: StringName) -> void: pastry_picked.emit(id))
	_tray.closed.connect(func() -> void: tray_closed.emit())
	_ticket_rail.ticket_picked.connect(func(index: int) -> void: ticket_picked.emit(index))
	_ticket_rail.closed.connect(func() -> void: ticket_rail_closed.emit())
	_end_card.continued.connect(func() -> void: end_card_continued.emit())
	_fast_forward.visible = false
	_close_shop.visible = false
	_leave_confirm.visible = false
	_interact_button.visible = false
	InputMode.mode_changed.connect(func(_touch: bool) -> void: _refresh_hint())
	_refresh_hint()


func _refresh_hint() -> void:
	if InputMode.is_touch():
		_hint.text = touch_controls_hint
	else:
		_hint.text = controls_hint + (fast_forward_hint if _fast_forward.visible else "")


## Closed shop: red title and [param text] (default: bake tonight first). No session buttons.
func show_closed(text: String = "") -> void:
	_title.text = closed_title
	_title.add_theme_color_override(&"font_color", closed_color)
	_status.text = text if not text.is_empty() else closed_text
	_close_shop.visible = false
	set_fast_forward(false, false)


## Open shop: green title, [param status] (the live session's text, set by the shop front) and Close shop.
func show_open(status: String) -> void:
	_title.text = open_title
	_title.add_theme_color_override(&"font_color", open_color)
	_status.text = status
	_close_shop.visible = true


## The fast-forward button: shown while [param shown]; [param fast] (already fast) names the next press "serve
## the orders now"; [param cafe] (the cafe is open) names it "skip to closing time".
func set_fast_forward(shown: bool, fast: bool, cafe: bool = false) -> void:
	_fast_forward.text = run_out_text if cafe else (finish_now_text if fast else fast_forward_text)
	if _fast_forward.visible != shown:
		_fast_forward.visible = shown
		_refresh_hint()


## Touch mode: what the interact button does now ("" hides it).
func set_interaction(verb: String) -> void:
	_interact_button.text = verb.capitalize()
	_interact_button.visible = not verb.is_empty()


## The interaction prompt over the world: [param text] centred above [param screen_point] ("" hides it). It hangs
## above the bubbles so a guest's order never hides it.
func show_prompt(text: String, screen_point: Vector2) -> void:
	_world_prompt.visible = not text.is_empty()
	if text.is_empty():
		return
	if _world_prompt.text != text:
		_world_prompt.text = text
		_world_prompt.reset_size()
	_world_prompt.position = screen_point - Vector2(_world_prompt.size.x * 0.5, _world_prompt.size.y)


func prompt_text() -> String:
	return _world_prompt.text if _world_prompt.visible else ""


## What the witch carries, floating above her head.
func get_held_badge() -> HeldItemBadge:
	return _held_badge


## Asks "Leaving closes the shop for today" (Leave emits [signal leave_confirmed], Stay closes it).
func show_leave_confirm() -> void:
	_leave_confirm.visible = true
	_stay_button.grab_focus.call_deferred()


func hide_leave_confirm() -> void:
	_leave_confirm.visible = false


func is_leave_confirm_shown() -> bool:
	return _leave_confirm.visible


## While a panel (tray, confirm, end card) is up the touch stick and interact button stand aside.
func set_touch_controls_hidden(hidden: bool) -> void:
	_touch_controls.hidden_by_owner = hidden


func get_tray() -> CounterTray:
	return _tray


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


func get_fast_forward_button() -> Button:
	return _fast_forward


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
