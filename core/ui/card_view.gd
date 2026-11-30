@tool
class_name CardView
extends PanelContainer
## Displays a [CardData] as a placeholder card box: name, cost, sacrifice value,
## art and rules text (SDD 11.3). Shared by combat, dungeon perks and rewards.
## Reports clicks upward with signals; it never acts on the card itself.

signal clicked(view: CardView)
signal double_clicked(view: CardView)
signal hovered_changed(view: CardView, is_hovered: bool)

const SIZE := Vector2(180, 250)

@export var card: CardData:
	set(value):
		card = value
		if is_node_ready():
			_refresh()
## Visual selection state (for pickers).
@export var selected: bool = false:
	set(value):
		selected = value
		if is_node_ready():
			_refresh_style()
## Dimmed look for unplayable / disabled cards.
@export var dimmed: bool = false:
	set(value):
		dimmed = value
		modulate = Color(1, 1, 1, 0.45) if dimmed else Color.WHITE

@onready var _name_label: Label = %NameLabel
@onready var _cost_label: Label = %CostLabel
@onready var _sacrifice_label: Label = %SacrificeLabel
@onready var _art: ArtView = %Art
@onready var _rules_label: Label = %RulesLabel
@onready var _rarity_label: Label = %RarityLabel

var _style: StyleBoxFlat


func _ready() -> void:
	custom_minimum_size = SIZE
	_style = (get_theme_stylebox(&"panel") as StyleBoxFlat).duplicate() if get_theme_stylebox(&"panel") is StyleBoxFlat else StyleBoxFlat.new()
	add_theme_stylebox_override(&"panel", _style)
	mouse_entered.connect(func() -> void: hovered_changed.emit(self, true))
	mouse_exited.connect(func() -> void: hovered_changed.emit(self, false))
	_refresh()


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT or not mb.pressed:
		return
	if mb.double_click:
		double_clicked.emit(self)
	else:
		clicked.emit(self)


func _refresh() -> void:
	if card == null:
		_name_label.text = "-"
		_cost_label.text = ""
		_sacrifice_label.text = ""
		_rules_label.text = ""
		_rarity_label.text = ""
		_art.texture = null
		_art.label_text = ""
		_refresh_style()
		return
	_name_label.text = card.display_name
	_cost_label.text = str(card.cost)
	_sacrifice_label.text = "+%d" % card.sacrifice_value
	_rules_label.text = card.get_rules_text()
	_rarity_label.text = ["", "Medium", "Rare"][card.rarity]
	_art.texture = card.art
	_art.color = card.placeholder_color
	_art.label_text = "" if card.art else "art"
	tooltip_text = card.description
	_refresh_style()


func _refresh_style() -> void:
	if _style == null:
		return
	_style.bg_color = Color(0.16, 0.13, 0.18)
	_style.set_border_width_all(6 if selected else 3)
	var rarity_border: Color = Color(0.7, 0.65, 0.55)
	if card != null:
		rarity_border = [Color(0.7, 0.65, 0.55), Color(0.4, 0.7, 1.0), Color(1.0, 0.75, 0.2)][card.rarity]
	_style.border_color = Color(0.3, 1.0, 0.5) if selected else rarity_border
	_style.set_corner_radius_all(10)
	_style.set_content_margin_all(8)
