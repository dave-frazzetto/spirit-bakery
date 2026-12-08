class_name CompostPanel
extends BakeryPanel
## The compost bin (Night Shift SDD 11.8b, PRD bakery-day-loop FR-2): view only. Lists how many of each
## ingredient spoiled after past shifts and how many of each pastry was left unsold at bedtime
## (GameState.compost, keyed by ingredient or recipe id), zero counts dimmed.

const ENTRY_SIZE := Vector2(300, 56)

## Designer-ordered list of ingredients and pastries to show (names and colours).
@export var book: RecipeBook = preload("res://data/recipe_book.tres")
## Alpha of an ingredient that never spoiled.
@export_range(0.1, 1.0) var empty_alpha: float = 0.35

## Ingredient id -> entry node.
var entries: Dictionary[StringName, Control] = {}

@onready var _grid: GridContainer = %CompostGrid
@onready var _pastry_grid: GridContainer = %PastryGrid
@onready var _empty_note: Label = %EmptyNote


func _ready() -> void:
	for ingredient: IngredientData in book.ingredients:
		entries[ingredient.id] = _make_entry(_grid, ingredient.placeholder_color)
	for recipe: RecipeData in book.recipes:
		entries[recipe.id] = _make_entry(_pastry_grid, recipe.placeholder_color)
	EventBus.compost_changed.connect(_on_data_changed)
	super._ready()


## Text shown for an ingredient or pastry, e.g. "Flour x3".
func entry_text(id: StringName) -> String:
	return (entries[id].get_child(1) as Label).text


func _refresh() -> void:
	if not is_node_ready():
		return
	var total: int = 0
	for ingredient: IngredientData in book.ingredients:
		var count: int = GameState.get_compost_count(ingredient.id)
		total += count
		var entry: Control = entries[ingredient.id]
		(entry.get_child(1) as Label).text = "%s x%d" % [ingredient.display_name, count]
		entry.modulate.a = 1.0 if count > 0 else empty_alpha
	for recipe: RecipeData in book.recipes:
		var count: int = GameState.get_compost_count(recipe.id)
		total += count
		var entry: Control = entries[recipe.id]
		(entry.get_child(1) as Label).text = "%s x%d" % [recipe.display_name, count]
		entry.modulate.a = 1.0 if count > 0 else empty_alpha
	_empty_note.visible = total == 0


func _make_entry(grid: GridContainer, color: Color) -> Control:
	var entry := HBoxContainer.new()
	entry.custom_minimum_size = ENTRY_SIZE
	entry.add_theme_constant_override(&"separation", 12)
	var swatch := ArtView.new()
	swatch.custom_minimum_size = Vector2(44, 44)
	swatch.color = color.lerp(Color(0.35, 0.4, 0.2), 0.45)
	swatch.border_width = 2.0
	entry.add_child(swatch)
	var label := Label.new()
	label.add_theme_font_size_override(&"font_size", 26)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	entry.add_child(label)
	grid.add_child(entry)
	return entry
