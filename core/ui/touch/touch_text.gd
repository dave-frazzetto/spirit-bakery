class_name TouchText
extends Node
## Gives its parent Label (or Button) other words on a touch screen ([InputMode]): "Tap" where the scene says
## "Click", "Double click" or a key. Add it as a child and set [member touch_text]; the parent's own text is the mouse
## and keyboard wording and stays as it is.

## The parent's text in touch mode.
@export_multiline var touch_text: String = ""

var _desktop_text: String = ""


func _ready() -> void:
	var parent: Node = get_parent()
	if not (parent is Label or parent is Button):
		push_warning("TouchText: the parent must be a Label or a Button")
		return
	_desktop_text = parent.get(&"text")
	InputMode.mode_changed.connect(func(_touch: bool) -> void: _apply())
	_apply()


func _apply() -> void:
	get_parent().set(&"text", touch_text if InputMode.is_touch() and not touch_text.is_empty() else _desktop_text)
