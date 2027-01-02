class_name WorldControls
extends Control
## The on-screen part of walking a room, shared by the shop front and the bakery: the floating interaction prompt hung
## over a spot, the controls hint along the bottom and, in touch mode ([InputMode]), a stick and an interact button
## that press the same Input Map actions as the keys. Presents only: the room decides what the prompt says and what
## the button names.

@export_multiline var controls_hint: String = "WASD / arrows: move    E: interact"
## The hint in touch mode (the buttons name themselves).
@export_multiline var touch_controls_hint: String = "Left thumb: move"

@onready var _prompt_plate: Control = %PromptPlate
@onready var _world_prompt: Label = %WorldPrompt
@onready var _hint_plate: Control = %HintPlate
@onready var _hint: Label = %HintLabel
@onready var _stick: Control = %Stick
@onready var _interact_button: Button = %InteractButton
@onready var _touch_controls: TouchOnly = %TouchControls


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_interact_button.visible = false
	_prompt_plate.visible = false
	InputMode.mode_changed.connect(func(_touch: bool) -> void: _refresh_hint())
	_refresh_hint()


func _refresh_hint() -> void:
	_hint.text = touch_controls_hint if InputMode.is_touch() else controls_hint


## Touch mode: what the interact button does now ("" hides it).
func set_interaction(verb: String) -> void:
	_interact_button.text = verb.capitalize()
	_interact_button.visible = not verb.is_empty()


## The interaction prompt over the world: [param text] centred above [param screen_point] ("" hides it).
func show_prompt(text: String, screen_point: Vector2) -> void:
	_prompt_plate.visible = not text.is_empty()
	if text.is_empty():
		return
	if _world_prompt.text != text:
		_world_prompt.text = text
		_prompt_plate.reset_size()
	_prompt_plate.position = (screen_point - Vector2(_prompt_plate.size.x * 0.5, _prompt_plate.size.y)).round()


func prompt_text() -> String:
	return _world_prompt.text if _prompt_plate.visible else ""


## The touch interact button's words ("" while it is hidden).
func interact_text() -> String:
	return _interact_button.text if _interact_button.visible else ""


## While a panel is up the touch stick and interact button stand aside.
func set_touch_controls_hidden(hidden: bool) -> void:
	_touch_controls.hidden_by_owner = hidden


## Hides the hint along the bottom (a panel covers the room).
func set_hint_visible(shown: bool) -> void:
	_hint_plate.visible = shown
