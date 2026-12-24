class_name DisplayShelf
extends Node3D
## The shop front's display shelf: shows today's pastries (GameState.crafted_goods, then the jinxed ones of
## GameState.jinxed_goods wearing the purple wisp, PRD pastry-time-timing-bar) as small billboards of the recipe icons
## (its placeholder colour when it has none) along its top, and follows the stock as customers buy. Presentation only.

## The billboard prefab one pastry is drawn with.
@export var pastry_scene: PackedScene
## Width (metres, along x) the pastries are spread over, centred on the shelf.
@export_range(0.5, 20.0, 0.1) var display_width: float = 3.6
## Height (metres) of the shelf top the pastries stand on.
@export_range(0.0, 5.0, 0.05) var top_height: float = 1.06
## Size of one pastry billboard in metres.
@export var pastry_size: Vector2 = Vector2(0.36, 0.3)
## The wisp of purple smoke drawn over a jinxed pastry (the same art as [member ItemIcon.jinxed]).
@export var jinx_wisp: Texture2D
## At most this many pastries are drawn (a big stock is shown as a full shelf).
@export_range(1, 60) var max_shown: int = 18

@onready var _pastries: Node3D = $Pastries


func _ready() -> void:
	EventBus.crafted_goods_changed.connect(refresh)
	refresh()


## Rebuilds the pastries from the current stock.
func refresh() -> void:
	for child: Node in _pastries.get_children():
		child.queue_free()
	if pastry_scene == null:
		return
	var recipes: Array[RecipeData] = []
	var jinxed: Array[bool] = []
	var book: RecipeBook = DayCycle.book()
	var stacks: Array[Dictionary] = [GameState.crafted_goods, GameState.jinxed_goods]
	for index: int in stacks.size():
		var stock: Dictionary = stacks[index]
		var is_jinxed: bool = index == 1
		for recipe: RecipeData in book.recipes:
			if recipe == null:
				continue
			for i: int in stock.get(recipe.id, 0):
				recipes.append(recipe)
				jinxed.append(is_jinxed)
		# Stock not in the book still shows, as a neutral block.
		for id: StringName in stock:
			if _find(book, id) == null:
				for i: int in stock[id]:
					recipes.append(null)
					jinxed.append(is_jinxed)
	var shown: int = mini(recipes.size(), max_shown)
	if shown == 0:
		return
	var rows: int = 2 if shown > max_shown / 2 else 1
	var per_row: int = ceili(float(shown) / rows)
	for i: int in shown:
		var row: int = i / per_row
		var col: int = i % per_row
		var pastry := pastry_scene.instantiate() as PlaceholderBillboard
		pastry.block_size = pastry_size
		var recipe: RecipeData = recipes[i]
		pastry.texture = recipe.icon if recipe != null else null
		pastry.color = recipe.placeholder_color if recipe != null else Color(0.9, 0.8, 0.6)
		pastry.eyes = false
		pastry.label_text = ""
		var spacing: float = display_width / maxf(per_row, 1)
		var x: float = -display_width * 0.5 + spacing * (col + 0.5)
		# The second row stands a little behind and higher, like a tiered shelf.
		pastry.position = Vector3(x, top_height + row * 0.28, -row * 0.18)
		_pastries.add_child(pastry)
		if jinxed[i] and jinx_wisp != null:
			var wisp := pastry_scene.instantiate() as PlaceholderBillboard
			wisp.block_size = pastry_size
			wisp.texture = jinx_wisp
			wisp.eyes = false
			wisp.label_text = ""
			wisp.position = pastry.position + Vector3(0.0, 0.0, 0.02)
			wisp.set_meta(&"wisp", true)
			_pastries.add_child(wisp)


## Pastries currently drawn (tests and screenshots).
func shown_count() -> int:
	var count: int = 0
	for child: Node in _pastries.get_children():
		if not child.is_queued_for_deletion() and not child.has_meta(&"wisp"):
			count += 1
	return count


static func _find(book: RecipeBook, id: StringName) -> RecipeData:
	for recipe: RecipeData in book.recipes:
		if recipe != null and recipe.id == id:
			return recipe
	return null
