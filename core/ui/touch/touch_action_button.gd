class_name TouchActionButton
extends Button
## An on-screen button for touch mode that presses an Input Map [member action] while a finger holds it, exactly as
## its keyboard key would (the game reads the action and never knows the difference). Takes no keyboard focus.

## The Input Map action to press (for example [code]interact[/code], [code]toggle_map[/code]).
@export var action: StringName = &""

var _held: bool = false


func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	button_down.connect(_send.bind(true))
	button_up.connect(_send.bind(false))
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree() and _held:
			_send(false))


func _send(pressed: bool) -> void:
	if action == &"" or not InputMap.has_action(action) or pressed == _held:
		return
	_held = pressed
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	event.strength = 1.0 if pressed else 0.0
	Input.parse_input_event(event)


func _exit_tree() -> void:
	if _held:
		_send(false)
