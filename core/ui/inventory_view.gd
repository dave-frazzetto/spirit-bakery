class_name InventoryView
extends Control
## Shared inventory overlay (bakery pantry, dungeon `I` key): a dimmed full-screen
## panel with the ingredient counts (all ingredients of the [RecipeBook], zero
## counts dimmed) and the crafted goods counts (SDD 9.1), read from [GameState]; jinxed pastries show as their own
## entry with the jinxed wisp, only while there are some.
## Optional run gains ([method set_run_gains]) mark what was gained this run with a
## "+N this run" line under the entry, and the run's bones ([method set_run_bones]) a "Bones: N" line at the top. Close reports [signal closed]; the host decides
## what closing means.

signal closed()

const ITEM_ICON := preload("res://core/ui/item_icon.tscn")

## Designer-ordered list of ingredients and recipes to show.
@export var book: RecipeBook = preload("res://data/recipe_book.tres")
## Alpha of an entry the player has none of.
@export_range(0.1, 1.0) var empty_alpha: float = 0.35
## Colour of the "+N" run-gain marker.
@export var gain_color: Color = Color(0.55, 1.0, 0.55)

## Ingredient id -> entry node (read by tests).
var ingredient_entries: Dictionary[StringName, Control] = {}
## Recipe id -> entry node for crafted goods.
var good_entries: Dictionary[StringName, Control] = {}
## Recipe id -> entry node for jinxed pastries (hidden at 0).
var jinxed_entries: Dictionary[StringName, Control] = {}

## Ingredient id -> amount gained this run (empty: no markers, e.g. in the bakery).
var _run_gains: Dictionary[StringName, int] = {}

@onready var _ingredients_grid: GridContainer = %IngredientsGrid
@onready var _goods_grid: GridContainer = %GoodsGrid
@onready var _close_button: Button = %CloseButton
@onready var _bones_label: Label = %BonesLabel


func _ready() -> void:
	for ingredient: IngredientData in book.ingredients:
		ingredient_entries[ingredient.id] = _make_entry(_ingredients_grid, ingredient)
	for recipe: RecipeData in book.recipes:
		good_entries[recipe.id] = _make_entry(_goods_grid, recipe)
		jinxed_entries[recipe.id] = _make_entry(_goods_grid, recipe)
		_icon_of(jinxed_entries[recipe.id]).jinxed = true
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


## The count badge of an ingredient, e.g. "x3".
func ingredient_text(id: StringName) -> String:
	return "x%d" % _icon_of(ingredient_entries[id]).count


func good_text(id: StringName) -> String:
	return "x%d" % _icon_of(good_entries[id]).count


## The "+N" run-gain marker of an ingredient, or "" when it has none.
func ingredient_gain_text(id: StringName) -> String:
	var marker: Label = _marker_of(ingredient_entries[id])
	return marker.text if marker.visible else ""


func _refresh() -> void:
	if not is_node_ready():
		return
	for ingredient: IngredientData in book.ingredients:
		var count: int = GameState.get_ingredient_count(ingredient.id)
		var entry: Control = ingredient_entries[ingredient.id]
		_update_entry(entry, ingredient, count)
		var gained: int = _run_gains.get(ingredient.id, 0)
		var marker: Label = _marker_of(entry)
		marker.visible = gained > 0
		marker.text = "+%d" % gained if gained > 0 else ""
	for recipe: RecipeData in book.recipes:
		_update_entry(good_entries[recipe.id], recipe, GameState.get_crafted_count(recipe.id))
		var jinxed: int = GameState.get_jinxed_count(recipe.id)
		_update_entry(jinxed_entries[recipe.id], recipe, jinxed)
		jinxed_entries[recipe.id].visible = jinxed > 0


func _update_entry(entry: Control, item: Resource, count: int) -> void:
	_icon_of(entry).set_item(item, count)
	entry.modulate.a = 1.0 if count > 0 else empty_alpha


func _make_entry(grid: GridContainer, item: Resource) -> Control:
	var entry := HBoxContainer.new()
	entry.add_theme_constant_override(&"separation", 6)
	var icon: ItemIcon = ITEM_ICON.instantiate()
	icon.icon_size = ItemIcon.IconSize.MEDIUM
	entry.add_child(icon)
	var marker := Label.new()
	marker.theme_type_variation = TextStyle.label_type(TextStyle.Role.SMALL)
	marker.add_theme_color_override(&"font_color", gain_color)
	marker.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	marker.visible = false
	entry.add_child(marker)
	grid.add_child(entry)
	icon.set_item(item, 0)
	return entry


func _icon_of(entry: Control) -> ItemIcon:
	return entry.get_child(0) as ItemIcon


func _marker_of(entry: Control) -> Label:
	return entry.get_child(1) as Label
