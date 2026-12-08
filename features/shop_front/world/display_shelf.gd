class_name DisplayShelf
extends Node3D
## The shop front's display shelf: shows today's pastries (GameState.crafted_goods) as small placeholder billboards
## in each recipe's colour along its top, and follows the stock as customers buy. Presentation only.

## The billboard prefab one pastry is drawn with.
@export var pastry_scene: PackedScene
## Width (metres, along x) the pastries are spread over, centred on the shelf.
@export_range(0.5, 20.0, 0.1) var display_width: float = 3.6
## Height (metres) of the shelf top the pastries stand on.
@export_range(0.0, 5.0, 0.05) var top_height: float = 1.06
## Size of one pastry billboard in metres.
@export var pastry_size: Vector2 = Vector2(0.36, 0.3)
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
	var colors: Array[Color] = []
	var book: RecipeBook = DayCycle.book()
	for recipe: RecipeData in book.recipes:
		if recipe == null:
			continue
		for i: int in GameState.get_crafted_count(recipe.id):
			colors.append(recipe.placeholder_color)
	# Stock not in the book still shows, in a neutral colour.
	for id: StringName in GameState.crafted_goods:
		if _find(book, id) == null:
			for i: int in GameState.get_crafted_count(id):
				colors.append(Color(0.9, 0.8, 0.6))
	var shown: int = mini(colors.size(), max_shown)
	if shown == 0:
		return
	var rows: int = 2 if shown > max_shown / 2 else 1
	var per_row: int = ceili(float(shown) / rows)
	for i: int in shown:
		var row: int = i / per_row
		var col: int = i % per_row
		var pastry := pastry_scene.instantiate() as PlaceholderBillboard
		pastry.block_size = pastry_size
		pastry.color = colors[i]
		pastry.eyes = false
		pastry.label_text = ""
		var spacing: float = display_width / maxf(per_row, 1)
		var x: float = -display_width * 0.5 + spacing * (col + 0.5)
		# The second row stands a little behind and higher, like a tiered shelf.
		pastry.position = Vector3(x, top_height + row * 0.28, -row * 0.18)
		_pastries.add_child(pastry)


## Pastries currently drawn (tests and screenshots).
func shown_count() -> int:
	var count: int = 0
	for child: Node in _pastries.get_children():
		if not child.is_queued_for_deletion():
			count += 1
	return count


static func _find(book: RecipeBook, id: StringName) -> RecipeData:
	for recipe: RecipeData in book.recipes:
		if recipe != null and recipe.id == id:
			return recipe
	return null
