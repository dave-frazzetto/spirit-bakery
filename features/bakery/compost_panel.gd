class_name CompostPanel
extends BakeryPanel
## The compost bin (Night Shift SDD 11.8b, PRD bakery-day-loop FR-2): view only. Lists how many of each
## ingredient spoiled after past shifts and how many of each pastry was left unsold at bedtime
## (GameState.compost, keyed by ingredient or recipe id), zero counts dimmed.

const ITEM_ICON := preload("res://core/ui/item_icon.tscn")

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
		entries[ingredient.id] = _make_entry(_grid, ingredient)
	for recipe: RecipeData in book.recipes:
		entries[recipe.id] = _make_entry(_pastry_grid, recipe)
	EventBus.compost_changed.connect(_on_data_changed)
	super._ready()


## Count shown for an ingredient or pastry, e.g. "x3".
func entry_text(id: StringName) -> String:
	return "x%d" % (entries[id] as ItemIcon).count


func _refresh() -> void:
	if not is_node_ready():
		return
	var total: int = 0
	for ingredient: IngredientData in book.ingredients:
		total += _show(entries[ingredient.id], ingredient, GameState.get_compost_count(ingredient.id))
	for recipe: RecipeData in book.recipes:
		total += _show(entries[recipe.id], recipe, GameState.get_compost_count(recipe.id))
	_empty_note.visible = total == 0


func _show(entry: Control, item: Resource, count: int) -> int:
	(entry as ItemIcon).set_item(item, count)
	entry.modulate.a = 1.0 if count > 0 else empty_alpha
	return count


func _make_entry(grid: GridContainer, item: Resource) -> Control:
	var icon: ItemIcon = ITEM_ICON.instantiate()
	icon.icon_size = ItemIcon.IconSize.MEDIUM
	grid.add_child(icon)
	icon.set_item(item, 0)
	return icon
