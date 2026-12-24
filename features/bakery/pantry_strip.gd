class_name PantryStrip
extends PanelContainer
## The box-like pantry strip under the spell book (PRD bake-plan-slots FR-2): every discovered ingredient's icon with
## what is left of it after tonight's plan, updating live as the plan changes. [method highlight] lights the
## ingredients of the recipe under the pointer and marks in red the ones that cannot cover one more pastry.
## Display only: the panel feeds it.

const ITEM_ICON_SCENE: PackedScene = preload("res://core/ui/item_icon.tscn")

## Cell look: plain, a highlighted ingredient, and a short one.
@export var cell_style: StyleBox
@export var lit_style: StyleBox
@export var short_style: StyleBox
## Badge colour of an ingredient that is short for the hovered recipe.
@export var short_color: Color = Color(0.85, 0.12, 0.08)
## Shown when nothing is discovered yet.
@export var empty_text: String = "The pantry is empty"

## Ingredient id -> its icon, in strip order.
var icons: Dictionary[StringName, ItemIcon] = {}
var _cells: Dictionary[StringName, PanelContainer] = {}
var _lit: Dictionary[StringName, bool] = {}
var _short: Dictionary[StringName, bool] = {}

@onready var _row: HBoxContainer = %Cells
@onready var _empty: Label = %EmptyLabel


## Rebuilds the strip for [param ingredients] (in order).
func setup(ingredients: Array[IngredientData]) -> void:
	for child: Node in _row.get_children():
		_row.remove_child(child)
		child.queue_free()
	icons.clear()
	_cells.clear()
	for ingredient: IngredientData in ingredients:
		if ingredient == null or icons.has(ingredient.id):
			continue
		var cell := PanelContainer.new()
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
		var icon: ItemIcon = ITEM_ICON_SCENE.instantiate() as ItemIcon
		icon.icon_size = ItemIcon.IconSize.MEDIUM
		cell.add_child(icon)
		_row.add_child(cell)
		icon.set_item(ingredient, 0)
		icons[ingredient.id] = icon
		_cells[ingredient.id] = cell
	_empty.text = empty_text
	_empty.visible = icons.is_empty()
	clear_highlight()


## Shows [param counts] (ingredient id -> what is left after the plan).
func set_counts(counts: Dictionary) -> void:
	for id: StringName in icons:
		icons[id].set_item(icons[id].item, maxi(int(counts.get(id, 0)), 0))
	_restyle()


## Lights [param ingredient_ids]; those in [param short_ids] are marked short (red).
func highlight(ingredient_ids: Array[StringName], short_ids: Array[StringName]) -> void:
	_lit.clear()
	_short.clear()
	for id: StringName in ingredient_ids:
		_lit[id] = true
	for id: StringName in short_ids:
		_short[id] = true
	_restyle()


func clear_highlight() -> void:
	_lit.clear()
	_short.clear()
	_restyle()


func is_lit(id: StringName) -> bool:
	return _lit.has(id)


func is_short(id: StringName) -> bool:
	return _short.has(id)


func _restyle() -> void:
	for id: StringName in _cells:
		var style: StyleBox = cell_style
		if _short.has(id):
			style = short_style
		elif _lit.has(id):
			style = lit_style
		if style != null:
			_cells[id].add_theme_stylebox_override(&"panel", style)
		var badge: Label = icons[id].badge()
		if _short.has(id):
			badge.add_theme_color_override(&"font_color", short_color)
		else:
			badge.remove_theme_color_override(&"font_color")
		_cells[id].modulate = Color.WHITE if _lit.is_empty() or _lit.has(id) else Color(1, 1, 1, 0.55)
