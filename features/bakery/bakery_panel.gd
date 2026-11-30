class_name BakeryPanel
extends Control
## Base for the bakery's modal panels (recipes, inventory): a dimmed full-screen
## overlay with a Close button. Subclasses fill the content in [method _refresh].

signal closed()

@onready var _close_button: Button = %CloseButton


func _ready() -> void:
	_close_button.pressed.connect(close)
	EventBus.ingredients_changed.connect(_on_data_changed)
	EventBus.crafted_goods_changed.connect(_on_data_changed)
	_refresh()


func open() -> void:
	_refresh()
	show()


func close() -> void:
	if visible:
		hide()
		closed.emit()


func _on_data_changed() -> void:
	_refresh()


## Subclasses: re-read GameState and update the content.
func _refresh() -> void:
	pass
