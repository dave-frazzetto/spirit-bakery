class_name ShopHud
extends Control
## The shop front's HUD: the shared [DayHud] (day, Obols, Go to sleep), the shop's status, the fast-forward
## button, the controls hint, the customers' speech bubbles and the flying coins. Touch mode ([InputMode]) adds a
## stick and an interact button that press the same Input Map actions as the keys. Presents only; the fast-forward
## press goes upward as a signal.

## The fast-forward button was pressed.
signal fast_forward_pressed

@export_multiline var controls_hint: String = "WASD / arrows: move    E: kitchen door"
## Added to the keyboard hint while the fast-forward button shows.
@export var fast_forward_hint: String = "    F: fast forward"
## The hint in touch mode (the buttons name themselves).
@export_multiline var touch_controls_hint: String = "Left thumb: move"
@export var closed_title: String = "Closed"
@export_multiline var closed_text: String = "Bake in Pastry Time tonight to open the shop."
@export var open_title: String = "Open"
## Status while customers are still coming; %d is how many.
@export var customers_left_format: String = "Customers waiting: %d"
@export var all_served_text: String = "Every customer was served today."
@export var fast_forward_text: String = "Fast forward"
@export var finish_now_text: String = "Serve everyone now"
@export var closed_color: Color = Color(1.0, 0.55, 0.5)
@export var open_color: Color = Color(0.6, 1.0, 0.6)

@onready var _day_hud: DayHud = %DayHud
@onready var _title: Label = %StatusTitle
@onready var _status: Label = %StatusText
@onready var _fast_forward: Button = %FastForwardButton
@onready var _hint: Label = %HintLabel
@onready var _bubbles: Control = %Bubbles
@onready var _coins: CoinShower = %Coins
@onready var _stick: Control = %Stick
@onready var _interact_button: Button = %InteractButton


func _ready() -> void:
	_fast_forward.pressed.connect(func() -> void: fast_forward_pressed.emit())
	_fast_forward.visible = false
	_interact_button.visible = false
	InputMode.mode_changed.connect(func(_touch: bool) -> void: _refresh_hint())
	_refresh_hint()


func _refresh_hint() -> void:
	if InputMode.is_touch():
		_hint.text = touch_controls_hint
	else:
		_hint.text = controls_hint + (fast_forward_hint if _fast_forward.visible else "")


## Closed shop: red title, no fast forward.
func show_closed() -> void:
	_title.text = closed_title
	_title.add_theme_color_override(&"font_color", closed_color)
	_status.text = closed_text
	_fast_forward.visible = false
	_refresh_hint()


## Open shop with [param customers_left] customers still to be served; [param pace] names the fast-forward step.
func show_open(customers_left: int, pace: ShopQueue.Pace) -> void:
	_title.text = open_title
	_title.add_theme_color_override(&"font_color", open_color)
	_status.text = customers_left_format % customers_left if customers_left > 0 else all_served_text
	_fast_forward.visible = customers_left > 0 and pace != ShopQueue.Pace.INSTANT
	_fast_forward.text = fast_forward_text if pace == ShopQueue.Pace.NORMAL else finish_now_text
	_refresh_hint()


## Touch mode: what the interact button does now ("" hides it).
func set_interaction(verb: String) -> void:
	_interact_button.text = verb.capitalize()
	_interact_button.visible = not verb.is_empty()


## A speech bubble over the world (the host places it).
func add_bubble(bubble: SpeechBubble) -> void:
	_bubbles.add_child(bubble)


## Coins for [param amount] Obols fly from [param from] (screen) to the Obols counter.
func pop_coins(from: Vector2, amount: int, speed: float = 1.0) -> void:
	_coins.burst(from, _day_hud.coin_global_center(), amount, speed)


func get_day_hud() -> DayHud:
	return _day_hud


func get_fast_forward_button() -> Button:
	return _fast_forward


func status_text() -> String:
	return _status.text


func title_text() -> String:
	return _title.text
