class_name RecipeRow
extends PanelContainer
## One recipe in the recipe panel: icon, name, each ingredient as "have/need"
## (missing ones highlighted) and a Craft button that is only enabled when the
## recipe is affordable. The row only reports the click; the panel crafts.

signal craft_requested(recipe: RecipeData)

## Colour of an ingredient the player has enough of.
@export var have_color: Color = Color(0.8, 1.0, 0.8)
## Colour of an ingredient the player lacks (makes exotic recipes visible goals).
@export var missing_color: Color = Color(1.0, 0.35, 0.35)

var recipe: RecipeData
## Ingredient id -> the label showing "have/need" for it.
var ingredient_labels: Dictionary[StringName, Label] = {}

@onready var _icon: ArtView = %Icon
@onready var _name_label: Label = %NameLabel
@onready var _description_label: Label = %DescriptionLabel
@onready var _ingredients_box: HFlowContainer = %Ingredients
@onready var _craft_button: Button = %CraftButton


func _ready() -> void:
	_craft_button.pressed.connect(func() -> void: craft_requested.emit(recipe))
	_build()


## Shows [param new_recipe]; can be called before or after the row is in the tree.
func set_recipe(new_recipe: RecipeData) -> void:
	recipe = new_recipe
	if is_node_ready():
		_build()


## Re-reads GameState and updates counts, colours and the button.
func refresh() -> void:
	if recipe == null or not is_node_ready():
		return
	var need: Dictionary[StringName, int] = Crafting.required(recipe)
	for id: StringName in ingredient_labels:
		var have: int = GameState.get_ingredient_count(id)
		var label: Label = ingredient_labels[id]
		var part: IngredientAmount = _find_part(id)
		label.text = "%s %d/%d" % [part.ingredient.display_name, have, need[id]]
		label.add_theme_color_override(&"font_color", have_color if have >= need[id] else missing_color)
	_craft_button.disabled = not Crafting.can_craft(recipe, GameState.ingredients)


func is_missing(ingredient_id: StringName) -> bool:
	return Crafting.missing(recipe, GameState.ingredients).has(ingredient_id)


func _build() -> void:
	for child: Node in _ingredients_box.get_children():
		child.queue_free()
	ingredient_labels.clear()
	if recipe == null:
		return
	_icon.color = recipe.placeholder_color
	_icon.texture = recipe.icon
	_icon.label_text = ""
	_name_label.text = recipe.display_name
	_description_label.text = recipe.description
	for part: IngredientAmount in recipe.ingredients:
		if part == null or part.ingredient == null or ingredient_labels.has(part.ingredient.id):
			continue
		var label := Label.new()
		label.add_theme_font_size_override(&"font_size", 22)
		_ingredients_box.add_child(label)
		ingredient_labels[part.ingredient.id] = label
	refresh()


func _find_part(id: StringName) -> IngredientAmount:
	for part: IngredientAmount in recipe.ingredients:
		if part != null and part.ingredient != null and part.ingredient.id == id:
			return part
	return null
