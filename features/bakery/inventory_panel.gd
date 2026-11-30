class_name InventoryPanel
extends BakeryPanel
## Shows the ingredient counts (all ingredients of the [RecipeBook], zero counts
## dimmed) and the crafted goods counts (SDD 9.1).

const ENTRY_SIZE := Vector2(300, 56)

## Designer-ordered list of ingredients and recipes to show.
@export var book: RecipeBook = preload("res://data/recipe_book.tres")
## Alpha of an entry the player has none of.
@export_range(0.1, 1.0) var empty_alpha: float = 0.35

## Ingredient id -> entry node (read by tests).
var ingredient_entries: Dictionary[StringName, Control] = {}
## Recipe id -> entry node for crafted goods.
var good_entries: Dictionary[StringName, Control] = {}

@onready var _ingredients_grid: GridContainer = %IngredientsGrid
@onready var _goods_grid: GridContainer = %GoodsGrid


func _ready() -> void:
	for ingredient: IngredientData in book.ingredients:
		ingredient_entries[ingredient.id] = _make_entry(_ingredients_grid, ingredient.placeholder_color)
	for recipe: RecipeData in book.recipes:
		good_entries[recipe.id] = _make_entry(_goods_grid, recipe.placeholder_color)
	super._ready()


## Text shown for an ingredient, e.g. "Flour x3".
func ingredient_text(id: StringName) -> String:
	return _label_of(ingredient_entries[id]).text


func good_text(id: StringName) -> String:
	return _label_of(good_entries[id]).text


func _refresh() -> void:
	if not is_node_ready():
		return
	for ingredient: IngredientData in book.ingredients:
		var count: int = GameState.get_ingredient_count(ingredient.id)
		_update_entry(ingredient_entries[ingredient.id], ingredient.display_name, count)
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
	var label := Label.new()
	label.add_theme_font_size_override(&"font_size", 26)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	entry.add_child(label)
	grid.add_child(entry)
	return entry


func _label_of(entry: Control) -> Label:
	return entry.get_child(1) as Label
