class_name CounterTrays
extends Node3D
## The trays along the shop front's counter (ADR the-cafe-shift-is-two-hands-trays-and-a-two-minute-clock): one
## [PastryTray] per pastry stack in stock (a jinxed stack, PRD pastry-time-timing-bar, gets its own tray right after
## its recipe's normal one), spread evenly over [member width] metres centred on this node. The host lays them out
## once per stock ([method lay_out]; a tray stays, empty, until the next lay-out so nothing slides under the witch)
## and updates the counts as pastries are taken and put back ([method show_counts]). Presentation only.

## The tray prefab.
@export var tray_scene: PackedScene
## Width (metres, along x) the trays are spread over.
@export_range(0.5, 20.0, 0.1) var width: float = 4.0
## Widest gap from one tray's centre to the next (few trays stay close together, centred).
@export_range(0.3, 3.0, 0.05) var max_step: float = 0.95


## Builds one tray per stack: normal stacks of [param stock] and jinxed ones of [param jinxed] (recipe id -> count),
## in [param book] order (unknown ids after, as a neutral pile). Empty stacks get no tray.
func lay_out(stock: Dictionary, jinxed: Dictionary, book: RecipeBook) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	if tray_scene == null:
		return
	var ids: Array[StringName] = []
	if book != null:
		for recipe: RecipeData in book.recipes:
			if recipe != null and (stock.get(recipe.id, 0) > 0 or jinxed.get(recipe.id, 0) > 0):
				ids.append(recipe.id)
	for source: Dictionary in [stock, jinxed]:
		for id: StringName in source:
			if source[id] > 0 and not ids.has(id):
				ids.append(id)
	var stacks: Array[Dictionary] = []
	for id: StringName in ids:
		if stock.get(id, 0) > 0:
			stacks.append({"id": id, "jinxed": false, "count": stock[id]})
		if jinxed.get(id, 0) > 0:
			stacks.append({"id": id, "jinxed": true, "count": jinxed[id]})
	var step: float = minf(max_step, width / maxf(stacks.size(), 1))
	for i: int in stacks.size():
		var tray := tray_scene.instantiate() as PastryTray
		tray.setup(_find(book, stacks[i].id), stacks[i].id, stacks[i].jinxed)
		tray.set_count(stacks[i].count)
		tray.position = Vector3((i - (stacks.size() - 1) * 0.5) * step, 0.0, 0.0)
		add_child(tray)


## Shows the counts of [param stock] / [param jinxed] (recipe id -> count) on the laid-out trays (0 when missing).
func show_counts(stock: Dictionary, jinxed: Dictionary) -> void:
	for tray: PastryTray in trays():
		tray.set_count((jinxed if tray.jinxed else stock).get(tray.recipe_id, 0))


## The trays, left to right.
func trays() -> Array[PastryTray]:
	var out: Array[PastryTray] = []
	for child: Node in get_children():
		if child is PastryTray and not child.is_queued_for_deletion():
			out.append(child as PastryTray)
	return out


## The tray of [param recipe_id]'s normal or jinxed stack, null for none.
func tray_of(recipe_id: StringName, jinxed: bool = false) -> PastryTray:
	for tray: PastryTray in trays():
		if tray.recipe_id == recipe_id and tray.jinxed == jinxed:
			return tray
	return null


## The nearest tray [param body] can reach, null for none.
func nearest_in_reach(body: Node3D) -> PastryTray:
	var best: PastryTray = null
	for tray: PastryTray in trays():
		if tray.is_in_reach(body) and (best == null or tray.ground_distance(body) < best.ground_distance(body)):
			best = tray
	return best


static func _find(book: RecipeBook, id: StringName) -> RecipeData:
	if book == null:
		return null
	for recipe: RecipeData in book.recipes:
		if recipe != null and recipe.id == id:
			return recipe
	return null
