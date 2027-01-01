class_name HudBagButton
extends Button
## The dungeon HUD's inventory button: the bag icon and the ingredient count, laid out by its [code]Content[/code] child so the
## flying ingredients have a real icon to land on. The button grows with a longer count; it draws no text of its own.

@onready var _content: Control = $Content

var _base_width: float = 0.0


func _ready() -> void:
	_base_width = custom_minimum_size.x
	_content.minimum_size_changed.connect(_fit_content)
	_fit_content()


func _fit_content() -> void:
	var space: float = get_theme_stylebox(&"normal").get_minimum_size().x
	custom_minimum_size.x = maxf(_base_width, _content.get_combined_minimum_size().x + space)
