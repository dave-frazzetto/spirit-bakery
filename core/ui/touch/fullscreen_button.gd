class_name FullscreenButton
extends Button
## "Full screen" for phones and tablets in the browser: shown only in touch mode ([InputMode]) on the web build when
## the browser can go full screen and is not already (the page's web/head_include.html script does the request; the
## first tap of a visit also goes full screen). Hidden everywhere else, so mouse and keyboard menus never see it.


func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	pressed.connect(_go_fullscreen)
	InputMode.mode_changed.connect(func(_touch: bool) -> void: _refresh())
	_refresh()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_WM_SIZE_CHANGED:
		_refresh.call_deferred()


func _refresh() -> void:
	visible = InputMode.is_touch() and _can_go_fullscreen()


func _can_go_fullscreen() -> bool:
	if not OS.has_feature("web"):
		return false
	return bool(JavaScriptBridge.eval("!!(window.sbCanFullscreen && window.sbCanFullscreen() && !window.sbIsFullscreen())", true))


func _go_fullscreen() -> void:
	if OS.has_feature("web"):
		# The tap that pressed the button is a fresh user gesture, which the browser requires.
		JavaScriptBridge.eval("window.sbRequestFullscreen && window.sbRequestFullscreen()", true)
	_refresh.call_deferred()
