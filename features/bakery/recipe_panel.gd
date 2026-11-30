class_name RecipePanel
extends BakeryPanel
## Lists every recipe of the [RecipeBook] with have/need counts and a Craft
## button per row (SDD 9.4, 9.5). Crafting goes through [Crafting].

const ROW_SCENE: PackedScene = preload("res://features/bakery/recipe_row.tscn")

## Designer-ordered list of recipes to show.
@export var book: RecipeBook = preload("res://data/recipe_book.tres")

## One row per recipe, in book order.
var rows: Array[RecipeRow] = []

@onready var _rows_box: VBoxContainer = %Rows
@onready var _message: Label = %Message


func _ready() -> void:
	for recipe: RecipeData in book.recipes:
		var row: RecipeRow = ROW_SCENE.instantiate() as RecipeRow
		row.set_recipe(recipe)
		row.craft_requested.connect(_on_craft_requested)
		_rows_box.add_child(row)
		rows.append(row)
	super._ready()


func get_row(recipe_id: StringName) -> RecipeRow:
	for row: RecipeRow in rows:
		if row.recipe.id == recipe_id:
			return row
	return null


func _refresh() -> void:
	for row: RecipeRow in rows:
		row.refresh()


func _on_craft_requested(recipe: RecipeData) -> void:
	if Crafting.craft(recipe):
		_message.text = "Baked one %s! You now have %d." % [recipe.display_name, GameState.get_crafted_count(recipe.id)]
	else:
		_message.text = "Missing ingredients for %s." % recipe.display_name


func open() -> void:
	_message.text = "Gather ingredients in the Abyss to bake the red ones."
	super.open()
