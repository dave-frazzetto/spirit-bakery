class_name FightPile
extends TextureButton
## The draw or the discard pile of a fight: a small drawing of its cards in the familiar's colours (theme type "FightPile" of
## the UI set) with their number. A click opens the pile viewer (the scene does); the name is in the tooltip.

const THEME_TYPE := &"FightPile"

## Drawing: "deck" (card backs) or "discard" (one plain card).
@export_enum("deck", "discard") var piece: String = "deck"
## Name of the pile in the tooltip.
@export var title: String = "Draw pile"
## Brightness while the pointer is over it.
@export_range(1.0, 2.0, 0.05) var hover_light: float = 1.2

@onready var _number: Label = %Number


func _ready() -> void:
	_dress()
	mouse_entered.connect(func() -> void: self_modulate = Color(hover_light, hover_light, hover_light))
	mouse_exited.connect(func() -> void: self_modulate = Color.WHITE)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	show_count(0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and is_node_ready():
		_dress()


func show_count(count: int) -> void:
	_number.text = str(count)
	tooltip_text = "%s: %d" % [title, count]


func _dress() -> void:
	texture_normal = get_theme_icon(piece, THEME_TYPE)
	if piece == "discard":
		_number.add_theme_color_override(&"font_color", get_theme_color(&"card_number", THEME_TYPE))


func _draw() -> void:
	if has_focus(true):
		draw_style_box(get_theme_stylebox(&"focus", &"Button"), Rect2(Vector2.ZERO, size))
