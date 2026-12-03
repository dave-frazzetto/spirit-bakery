class_name TouchOnly
extends Control
## A container that is visible only in touch mode ([method InputMode.is_touch]); put the touch controls of a scene
## under it. It never takes the pointer itself. Set [member hidden_by_owner] to hide it regardless (for example
## while a scene's touch controls do not apply).

## Hides the controls even in touch mode (the owning scene decides when they apply).
var hidden_by_owner: bool = false:
	set(value):
		hidden_by_owner = value
		_refresh()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	InputMode.mode_changed.connect(func(_touch: bool) -> void: _refresh())
	_refresh()


func _refresh() -> void:
	visible = InputMode.is_touch() and not hidden_by_owner
