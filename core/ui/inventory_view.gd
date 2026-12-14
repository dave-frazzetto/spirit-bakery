class_name InventoryView
extends Control
## Shared inventory overlay (bakery pantry, dungeon `I` key): a dimmed full-screen
## panel with the ingredient counts (all ingredients of the [RecipeBook], zero
## counts dimmed) and the crafted goods counts (SDD 9.1), read from [GameState].
## Optional run gains ([method set_run_gains]) mark what was gained this run with a
## "+N this run" line under the entry, and the run's bones ([method set_run_bones]) a "Bones: N" line at the top. Close reports [signal closed]; the host decides
## what closing means.

signal closed()

const ENTRY_SIZE := Vector2(300, 56)

## Designer-ordered list of ingredients and recipes to show.
@export var book: RecipeBook = preload("res://data/recipe_book.tres")
## Alpha of an entry the player has none of.
@export_range(0.1, 1.0) var empty_alpha: float = 0.35
## Colour of the "+N this run" marker.
@export var gain_color: Color = Color(0.55, 1.0, 0.55)
## Font size of the "+N this run" marker.
@export_range(8, 64) var gain_font_size: int = 22

## Ingredient id -> entry node (read by tests).
var ingredient_entries: Dictionary[StringName, Control] = {}
## Recipe id -> entry node for crafted goods.
var good_entries: Dictionary[StringName, Control] = {}

## Ingredient id -> amount gained this run (empty: no markers, e.g. in the bakery).
var _run_gains: Dictionary[StringName, int] = {}

@onready var _ingredients_grid: GridContainer = %IngredientsGrid
@onready var _goods_grid: GridContainer = %GoodsGrid
@onready var _close_button: Button = %CloseButton
@onready var _bones_label: Label = %BonesLabel


func _ready() -> void:
	for ingredient: IngredientData in book.ingredients:
		ingredient_entries[ingredient.id] = _make_entry(_ingredients_grid, ingredient.placeholder_color)
	for recipe: RecipeData in book.recipes:
		good_entries[recipe.id] = _make_entry(_goods_grid, recipe.placeholder_color)
	_close_button.pressed.connect(close)
	EventBus.ingredients_changed.connect(_refresh)
	EventBus.crafted_goods_changed.connect(_refresh)
	_refresh()


func open() -> void:
	_refresh()
	show()


func close() -> void:
	if visible:
		hide()
		closed.emit()


## Marks the given ingredient gains ("+N this run"); an empty dictionary clears them.
func set_run_gains(gains: Dictionary[StringName, int]) -> void:
	_run_gains = gains.duplicate()
	_refresh()


## Shows "Bones: N" at the top (the dungeon run's bones); a negative [param bones] hides the line (the bakery).
func set_run_bones(bones: int) -> void:
	_bones_label.visible = bones >= 0
	_bones_label.text = "Bones: %d" % maxi(bones, 0)


## The bones line, or "" while it is hidden.
func bones_text() -> String:
	return _bones_label.text if _bones_label.visible else ""


## Text shown for an ingredient, e.g. "Flour x3".
func ingredient_text(id: StringName) -> String:
	return _label_of(ingredient_entries[id]).text


func good_text(id: StringName) -> String:
	return _label_of(good_entries[id]).text


## The "+N this run" marker of an ingredient, or "" when it has none.
func ingredient_gain_text(id: StringName) -> String:
	var marker: Label = _marker_of(ingredient_entries[id])
	return marker.text if marker.visible else ""


func _refresh() -> void:
	if not is_node_ready():
		return
	for ingredient: IngredientData in book.ingredients:
		var count: int = GameState.get_ingredient_count(ingredient.id)
		var entry: Control = ingredient_entries[ingredient.id]
		_update_entry(entry, ingredient.display_name, count)
		var gained: int = _run_gains.get(ingredient.id, 0)
		var marker: Label = _marker_of(entry)
		marker.visible = gained > 0
		marker.text = "+%d this run" % gained if gained > 0 else ""
	for recipe: RecipeData in book.recipes:
		_update_entry(good_entries[recipe.id], recipe.display_name, GameState.get_crafted_count(recipe.id))


func _update_entry(entry: Control, display_name: String, count: int) -> void:
	_label_of(entry).text = "%s x%d" % [display_name, count]
	entry.modulate.a = 1.0 if count > 0 else empty_alpha


func _make_entry(grid: GridContainer, color: Color) -> Control:
	var entry := HBoxContainer.new()
	entry.custom_minimum_size = ENTRY_SIZE
	entry.add_theme_constant_override(&"separation", 12)
	var swatch := ArtView.new()
	swatch.custom_minimum_size = Vector2(44, 44)
	swatch.color = color
	swatch.border_width = 2.0
	entry.add_child(swatch)
	var text_box := VBoxContainer.new()
	text_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text_box.add_theme_constant_override(&"separation", -4)
	entry.add_child(text_box)
	var label := Label.new()
	label.add_theme_font_size_override(&"font_size", 26)
	text_box.add_child(label)
	var marker := Label.new()
	marker.add_theme_font_size_override(&"font_size", gain_font_size)
	marker.add_theme_color_override(&"font_color", gain_color)
	marker.visible = false
	text_box.add_child(marker)
	grid.add_child(entry)
	return entry


func _label_of(entry: Control) -> Label:
	return entry.get_child(1).get_child(0) as Label


func _marker_of(entry: Control) -> Label:
	return entry.get_child(1).get_child(1) as Label
