class_name HudBagButton
extends Button
## The dungeon HUD's inventory button: the bag icon, the ingredient count and the "(I)" key hint, laid out by its
## [code]Content[/code] child (the button grows to fit it, it draws no text of its own). In touch mode ([InputMode])
## the key hint hides and the tap area grows to at least [member TouchSettings.hud_tap_min_size] around the button,
## so a finger finds it while the bar stays thin.

@onready var _content: Control = $Content
@onready var _key_hint: Control = $Content/KeyHint


func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	_content.minimum_size_changed.connect(_fit_content)
	InputMode.mode_changed.connect(func(_touch: bool) -> void: _apply_mode())
	_apply_mode()
	_fit_content()


func _apply_mode() -> void:
	_key_hint.visible = not InputMode.is_touch()


func _fit_content() -> void:
	custom_minimum_size.x = _content.get_combined_minimum_size().x


func _has_point(point: Vector2) -> bool:
	var rect := Rect2(Vector2.ZERO, size)
	if InputMode.is_touch():
		var tap: Vector2 = TouchSettings.get_default().hud_tap_min_size
		rect = rect.grow_individual(maxf(tap.x - size.x, 0.0) * 0.5, maxf(tap.y - size.y, 0.0) * 0.5,
				maxf(tap.x - size.x, 0.0) * 0.5, maxf(tap.y - size.y, 0.0) * 0.5)
	return rect.has_point(point)
